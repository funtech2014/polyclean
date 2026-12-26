import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../core/utils/geofence_utils.dart';
import '../core/utils/date_utils.dart';

class ReminderService {
  static final ReminderService _instance = ReminderService._internal();
  factory ReminderService() => _instance;
  ReminderService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// Initializes local notifications channel settings.
  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(android: androidSettings);

    await _localNotifications.initialize(settings: initSettings);
    _initialized = true;
  }

  /// Triggers a standard local system notification.
  Future<void> triggerLocalNotification(String title, String body) async {
    await initialize();

    const androidDetails = AndroidNotificationDetails(
      'campus_reminders_channel',
      'Campus Reminders',
      channelDescription:
          'Litter alerts and daily campus reminder notifications.',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const platformDetails = NotificationDetails(android: androidDetails);
    await _localNotifications.show(
      id: 999, // Overwrites active reminders to avoid spam
      title: title,
      body: body,
      notificationDetails: platformDetails,
    );
  }

  /// Evaluates whether the user qualifies for an in-app reminder today.
  /// If they qualify, updates their lastRemindedOn date-key, fires a local notification,
  /// and returns the campus name for UI rendering.
  Future<String?> evaluateAndMarkReminderQualifies() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return null;

    final userData = await supabase
        .from(DbTables.profiles)
        .select()
        .eq('id', uid)
        .maybeSingle();
    if (userData == null) return null;

    final bool dailyOn = userData['dailyRemindersOn'] ?? false;
    final bool active = userData['isActive'] ?? true;
    if (!dailyOn || !active) return null;

    // Calculate Today's Date-Key in Africa/Lagos Timezone (UTC + 1)
    final nowLagos = DateTime.now().toUtc().add(const Duration(hours: 1));
    final dateKey =
        "${nowLagos.year}-${nowLagos.month.toString().padLeft(2, '0')}-${nowLagos.day.toString().padLeft(2, '0')}";

    // Check Local SharedPreferences Cache first (instant and offline-safe)
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}

    if (prefs != null) {
      final localLast = prefs.getString('local_last_reminded_on');
      if (localLast == dateKey) {
        print(
          'ReminderService: User already reminded today locally ($dateKey).',
        );
        return null;
      }
    }

    final String? lastRemindedOn = userData['lastRemindedOn'];
    if (lastRemindedOn == dateKey) {
      print(
        'ReminderService: User already reminded today in the database ($dateKey) in Lagos.',
      );
      // Keep local cache in sync
      if (prefs != null) {
        try {
          await prefs.setString('local_last_reminded_on', dateKey);
        } catch (_) {}
      }
      return null;
    }

    final lastLocationAt = AppDateUtils.parseDateTime(
      userData['lastLocationAt'],
    );
    if (lastLocationAt == null) return null;

    // Reject positions captured more than 12 hours ago
    if (DateTime.now().difference(lastLocationAt) > const Duration(hours: 12)) {
      print(
        'ReminderService: Last position timestamp is stale (older than 12 hours).',
      );
      return null;
    }

    final double? lat = (userData['lastLat'] as num?)?.toDouble();
    final double? lng = (userData['lastLng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;

    // Check containing campus polygon
    final campuses = await supabase.from(DbTables.campuses).select();
    for (final data in campuses) {
      final polygonList = data['polygon'] as List?;
      if (polygonList == null) continue;

      final polygon = polygonList
          .map((p) => Map<String, dynamic>.from(p as Map))
          .toList();
      final double buffer =
          (data['campusBufferMetres'] as num?)?.toDouble() ?? 0.0;

      final isInside = GeofenceUtils.isPointInPolygon(lat, lng, polygon);
      final distance = GeofenceUtils.distanceToPolygonEdge(lat, lng, polygon);

      if (isInside || distance <= buffer) {
        final campusName = data['name'] ?? 'Campus';

        // Mark as reminded using an atomic RPC so concurrent evaluations
        // (e.g. background task + foreground open at the same moment)
        // cannot both "win" the same day, mirroring the Firestore transaction.
        final wasReminded =
            await supabase.rpc(
                  'try_mark_reminded',
                  params: {'p_user_id': uid, 'p_date_key': dateKey},
                )
                as bool;

        if (!wasReminded) {
          return null;
        }

        // Mark as reminded in Local SharedPreferences Cache
        if (prefs != null) {
          try {
            await prefs.setString('local_last_reminded_on', dateKey);
          } catch (_) {}
        }

        // Fire local push
        await triggerLocalNotification(
          'Keep $campusName Clean! 🌿',
          'Hey! Spot some litter on campus? Let\'s keep the environment sparkling clean today!',
        );

        return campusName;
      }
    }

    return null;
  }
}
