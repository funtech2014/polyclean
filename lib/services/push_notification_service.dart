import 'dart:async';
import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../models/notification_model.dart';
import '../models/report_model.dart';
import 'reminder_service.dart';

/// Singleton service establishing client-side push notification stream-observers
/// linked directly to local system notifications.
class PushNotificationService {
  static final PushNotificationService _instance =
      PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  StreamSubscription<List<Map<String, dynamic>>>?
  _userNotificationsSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _adminReportsSubscription;

  /// Initializes live table listeners based on user roles and identity.
  void initialize(String uid, String role) {
    // 1. Dispose of any stale legacy subscriptions
    cancelAllSubscriptions();

    print(
      'PushNotificationService: Initializing observers for $role ($uid)...',
    );

    // Everyone — including admins — observes their own notifications
    // rows, so anything addressed to them (e.g. the "Bin Reported
    // Full" row written by notifyAdmins) becomes a real device push and not
    // just a silent entry in the bell list.
    _setupUserNotificationsObserver(uid);

    if (role == 'admin') {
      _setupAdminReportsObserver();
    }
  }

  /// Cancels and nullifies all active Supabase Realtime stream subscriptions.
  void cancelAllSubscriptions() {
    _userNotificationsSubscription?.cancel();
    _userNotificationsSubscription = null;

    _adminReportsSubscription?.cancel();
    _adminReportsSubscription = null;

    print('PushNotificationService: All subscriptions successfully cancelled.');
  }

  /// Listens to the user-specific notifications rows via Realtime.
  void _setupUserNotificationsObserver(String uid) {
    bool isFirstRun = true;
    final seenIds = <String>{};

    _userNotificationsSubscription = supabase
        .from(DbTables.notifications)
        .stream(primaryKey: ['id'])
        .eq('userId', uid)
        .order('createdAt', ascending: false)
        .limit(10)
        .listen(
          (rows) {
            if (rows.isEmpty) {
              isFirstRun = false;
              return;
            }

            // Establish baseline on first load to prevent retroactively firing old pushes
            if (isFirstRun) {
              isFirstRun = false;
              seenIds.addAll(rows.map((r) => r['id'] as String));
              print(
                'PushNotificationService: User notifications baseline established with ${rows.length} records.',
              );
              return;
            }

            for (final row in rows) {
              final id = row['id'] as String;
              if (seenIds.contains(id)) continue;
              seenIds.add(id);

              final notif = NotificationModel.fromMap(row, id);
              if (!notif.skipPush && !notif.isRead) {
                final ageSeconds = DateTime.now()
                    .difference(notif.createdAt)
                    .inSeconds
                    .abs();
                // Only fire notifications created within the last 2 minutes
                if (ageSeconds < 120) {
                  ReminderService().triggerLocalNotification(
                    notif.title,
                    notif.body,
                  );
                }
              }
            }
          },
          onError: (error) {
            print('PushNotificationService Error (user_notifications): $error');
          },
        );
  }

  /// Listens to global litter reports to alert administrators of new filings.
  void _setupAdminReportsObserver() {
    bool isFirstRun = true;
    final seenIds = <String>{};

    _adminReportsSubscription = supabase
        .from(DbTables.reports)
        .stream(primaryKey: ['id'])
        .order('createdAt', ascending: false)
        .limit(5)
        .listen(
          (rows) {
            if (rows.isEmpty) {
              isFirstRun = false;
              return;
            }

            // Establish baseline on first load
            if (isFirstRun) {
              isFirstRun = false;
              seenIds.addAll(rows.map((r) => r['id'] as String));
              print(
                'PushNotificationService: Admin reports baseline established.',
              );
              return;
            }

            for (final row in rows) {
              final id = row['id'] as String;
              if (seenIds.contains(id)) continue;
              seenIds.add(id);

              final report = ReportModel.fromMap(row, id);
              // Bin-full reports already deliver their own, more specific
              // "Bin Reported Full" notification via notifyAdmins (which now
              // pushes) — skipping them here keeps it to one push per event.
              if (report.status == 'pending' &&
                  report.reportType != 'bin_full') {
                final ageSeconds = DateTime.now()
                    .difference(report.createdAt)
                    .inSeconds
                    .abs();
                // Only fire notifications created within the last 2 minutes
                if (ageSeconds < 120) {
                  ReminderService().triggerLocalNotification(
                    'New Litter Report Filed! 🚨',
                    '"${report.title}" reported at ${report.locationName}.',
                  );
                }
              }
            }
          },
          onError: (error) {
            print('PushNotificationService Error (admin_reports): $error');
          },
        );
  }

  // NOTE: the former _setupAdminBinsObserver was removed deliberately. A bin
  // being marked Full is a signal for *users* near that bin, not for admins
  // (who are the ones marking it). That notification is now sent server-side
  // from BinService.updateFillLevel via
  // NotificationService.notifyUsersNearLocation.
}
