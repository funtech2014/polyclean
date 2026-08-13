import 'dart:io';
import 'package:flutter/material.dart';
import '../models/report_model.dart';
import '../services/report_service.dart';

/// Provider managing the waste reports state and wrapping the ReportService.
class ReportProvider extends ChangeNotifier {
  final ReportService _reportService;

  bool _isLoading = false;
  String? _errorMessage;

  ReportProvider(this._reportService);

  // Getters
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Exposes the stream of all reports (for admins).
  Stream<List<ReportModel>> streamAllReports({String? status}) {
    return _reportService.streamAllReports(status: status);
  }

  /// Exposes the stream of reports submitted by a specific user.
  Stream<List<ReportModel>> streamUserReports(String uid) {
    return _reportService.streamUserReports(uid);
  }

  /// Streams details for a single report.
  Stream<ReportModel> streamSingleReport(String reportId) {
    return _reportService.streamSingleReport(reportId);
  }

  /// Streams the activity feed of reports linked to a specific bin.
  Stream<List<ReportModel>> streamReportsByBin(String binId) {
    return _reportService.streamReportsByBin(binId);
  }

  /// Creates a report, optionally uploading a picture, wrapping the service call.
  Future<void> createReport(ReportModel report, File? image) async {
    _setLoading(true);
    _clearError();
    try {
      await _reportService.createReport(report, image);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Updates status and assigned cleaning crew for a report, auto-dispatching push notifications.
  Future<void> updateStatus(
    String reportId,
    String newStatus, {
    String? adminNote,
    String? assignedTo,
  }) async {
    _setLoading(true);
    _clearError();
    try {
      await _reportService.updateStatus(
        reportId,
        newStatus,
        adminNote: adminNote,
        assignedTo: assignedTo,
      );
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Deletes a report and associated storage assets.
  Future<void> deleteReport(String reportId) async {
    _setLoading(true);
    _clearError();
    try {
      await _reportService.deleteReport(reportId);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Retrieves a map of report counts aggregated by status for admin dashboards.
  Future<Map<String, int>> getReportCounts() async {
    _setLoading(true);
    _clearError();
    try {
      return await _reportService.getReportCounts();
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Fetches the average response/resolution duration in decimal hours.
  Future<double> getAverageResponseTimeHours() async {
    _setLoading(true);
    _clearError();
    try {
      return await _reportService.getAverageResponseTimeHours();
    } catch (e) {
      _setError(e.toString());
      return 0.0;
    } finally {
      _setLoading(false);
    }
  }

  // State helpers
  void _setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  void _setError(String msg) {
    _errorMessage = msg;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
