import 'dart:io';
import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/date_utils.dart';
import '../models/report_model.dart';
import '../models/notification_model.dart';
import 'notification_service.dart';
import 'storage_service.dart';

/// Pure service managing waste reports, counts, status updates, and auto-notifications.
class ReportService {
  final NotificationService _notificationService;
  final StorageService _storageService;

  ReportService(this._notificationService, this._storageService);

  /// Creates a new waste report.
  /// If an image is provided, uploads it first to Storage under polyclean/reports/{reportId}.jpg
  Future<void> createReport(ReportModel report, File? image) async {
    try {
      String? imageUrl = report.imageUrl;

      if (image != null) {
        final storagePath = 'reports/${report.reportId}.jpg';
        imageUrl = await _storageService.uploadImage(image, storagePath);
      }

      final updatedReport = report.copyWith(imageUrl: imageUrl);
      final reportMap = updatedReport.toMap();

      // Precise createdAt at write time, matching Firestore's serverTimestamp intent.
      reportMap['createdAt'] = AppDateUtils.serverTimestamp();

      await supabase.from(DbTables.reports).insert({
        'id': report.reportId,
        ...reportMap,
      });
    } catch (e) {
      throw 'Failed to create report: ${e.toString()}';
    }
  }

  /// Streams all reports in descending order of creation for admins.
  /// Optionally filters by status.
  ///
  /// Includes `bin_full` reports (filed from a bin's detail screen) alongside
  /// general litter reports, so admins see every report regardless of where in
  /// the app it was raised.
  Stream<List<ReportModel>> streamAllReports({String? status}) {
    final base = supabase.from(DbTables.reports).stream(primaryKey: ['id']);
    final filtered = status != null ? base.eq('status', status) : base;
    return filtered.order('createdAt', ascending: false).map((rows) {
      return rows
          .map((row) => ReportModel.fromMap(row, row['id'] as String))
          .toList();
    });
  }

  /// Streams reports filed by a specific user, including any bins they
  /// reported as full.
  Stream<List<ReportModel>> streamUserReports(String uid) {
    return supabase
        .from(DbTables.reports)
        .stream(primaryKey: ['id'])
        .eq('userId', uid)
        .order('createdAt', ascending: false)
        .map((rows) {
          return rows
              .map((row) => ReportModel.fromMap(row, row['id'] as String))
              .toList();
        });
  }

  /// Streams all reports linked to a specific bin (both general litter reports
  /// that mention the bin and dedicated `reportType: 'bin_full'` reports),
  /// newest first — used as the bin's activity feed.
  Stream<List<ReportModel>> streamReportsByBin(String binId) {
    return supabase
        .from(DbTables.reports)
        .stream(primaryKey: ['id'])
        .eq('binId', binId)
        .order('createdAt', ascending: false)
        .map((rows) {
          return rows
              .map((row) => ReportModel.fromMap(row, row['id'] as String))
              .toList();
        });
  }

  /// Streams a single report by its ID.
  Stream<ReportModel> streamSingleReport(String reportId) {
    return supabase
        .from(DbTables.reports)
        .stream(primaryKey: ['id'])
        .eq('id', reportId)
        .map((rows) {
          if (rows.isEmpty) {
            throw 'Report does not exist';
          }
          return ReportModel.fromMap(rows.first, rows.first['id'] as String);
        });
  }

  /// Updates the status, assigned admin, and response note for a report.
  /// Sets `updatedAt` to now, and `resolvedAt` to now if marked as resolved.
  /// Automatically sends a notification to the reporting student/staff.
  Future<void> updateStatus(
    String reportId,
    String newStatus, {
    String? adminNote,
    String? assignedTo,
  }) async {
    try {
      final Map<String, dynamic> updates = {
        'status': newStatus,
        'updatedAt': AppDateUtils.serverTimestamp(),
      };

      if (adminNote != null) updates['adminNote'] = adminNote;
      if (assignedTo != null) updates['assignedTo'] = assignedTo;

      if (newStatus == AppConstants.statusResolved) {
        updates['resolvedAt'] = AppDateUtils.serverTimestamp();
      }

      // A single UPDATE...RETURNING is atomic in Postgres, so no explicit
      // transaction is needed the way Firestore required one.
      final row = await supabase
          .from(DbTables.reports)
          .update(updates)
          .eq('id', reportId)
          .select()
          .single();
      final report = ReportModel.fromMap(row, reportId);

      // Send automated status update notification to reporter
      final statusLabel = newStatus.replaceAll('_', ' ');
      final title =
          'Report ${statusLabel[0].toUpperCase()}${statusLabel.substring(1)}';

      String body =
          'Your report "${report.title}" status has been updated to "$statusLabel".';
      if (adminNote != null && adminNote.trim().isNotEmpty) {
        body += ' Note from Admin: "$adminNote"';
      }

      final notification = NotificationModel(
        notificationId: '', // generated inside sendToUser
        title: title,
        body: body,
        type: AppConstants.notificationStatusUpdate,
        relatedReportId: reportId,
        createdAt: DateTime.now(),
      );

      await _notificationService.sendToUser(report.userId, notification);
    } catch (e) {
      throw 'Failed to update report status: ${e.toString()}';
    }
  }

  /// Deletes a report row and cleans up its associated photo in Storage.
  Future<void> deleteReport(String reportId) async {
    try {
      final doc = await supabase
          .from(DbTables.reports)
          .select()
          .eq('id', reportId)
          .maybeSingle();
      if (doc == null) return;

      final report = ReportModel.fromMap(doc, reportId);

      // Clean up Storage image if it exists
      if (report.imageUrl != null && report.imageUrl!.trim().isNotEmpty) {
        await _storageService.deleteImage(report.imageUrl!);
      }

      // Delete report row
      await supabase.from(DbTables.reports).delete().eq('id', reportId);
    } catch (e) {
      throw 'Failed to delete report: ${e.toString()}';
    }
  }

  /// Tallies totals per report status for the admin dashboard counters.
  /// Counts every report, including bins reported as full.
  Future<Map<String, int>> getReportCounts() async {
    try {
      final docs = await supabase
          .from(DbTables.reports)
          .select('status, reportType');

      int pending = 0;
      int inProgress = 0;
      int resolved = 0;
      int rejected = 0;

      for (final data in docs) {
        final status = data['status'] as String?;
        if (status == AppConstants.statusPending) {
          pending++;
        } else if (status == AppConstants.statusInProgress) {
          inProgress++;
        } else if (status == AppConstants.statusResolved) {
          resolved++;
        } else if (status == AppConstants.statusRejected) {
          rejected++;
        }
      }

      return {
        AppConstants.statusPending: pending,
        AppConstants.statusInProgress: inProgress,
        AppConstants.statusResolved: resolved,
        AppConstants.statusRejected: rejected,
      };
    } catch (e) {
      throw 'Failed to calculate report counts: ${e.toString()}';
    }
  }

  /// Computes the average response time (in hours) of all resolved reports.
  /// Calculated as: resolvedAt - createdAt. Returns 0.0 if empty.
  Future<double> getAverageResponseTimeHours() async {
    try {
      final docs = await supabase
          .from(DbTables.reports)
          .select('reportType, createdAt, resolvedAt')
          .eq('status', AppConstants.statusResolved);

      if (docs.isEmpty) return 0.0;

      double totalHours = 0.0;
      int count = 0;

      for (final data in docs) {
        final createdAt = AppDateUtils.parseDateTime(data['createdAt']);
        final resolvedAt = AppDateUtils.parseDateTime(data['resolvedAt']);

        if (createdAt != null && resolvedAt != null) {
          final difference = resolvedAt.difference(createdAt);
          totalHours += difference.inMinutes / 60.0;
          count++;
        }
      }

      return count > 0 ? (totalHours / count) : 0.0;
    } catch (e) {
      print('Warning: Failed to calculate response time: $e');
      return 0.0;
    }
  }
}
