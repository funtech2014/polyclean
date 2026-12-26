import 'package:uuid/uuid.dart';
import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/geofence_utils.dart';
import '../core/utils/date_utils.dart';
import '../models/notification_model.dart';

/// How close a user must be to a bin to be told it is full. Campus-scale —
/// tune here if alerts feel too broad or too narrow.
const double nearbyRadiusMetres = 500;

const _uuid = Uuid();

/// Pure service handling in-app notifications and broadcast alerts.
class NotificationService {
  /// Sends an individual notification to a specific user.
  Future<void> sendToUser(String uid, NotificationModel notification) async {
    try {
      final id = notification.notificationId.isEmpty
          ? _uuid.v4()
          : notification.notificationId;
      final finalNotif = notification.copyWith(notificationId: id);
      await supabase.from(DbTables.notifications).insert({
        'id': id,
        'userId': uid,
        ...finalNotif.toMap(),
      });
    } catch (e) {
      throw 'Failed to send notification: ${e.toString()}';
    }
  }

  /// Broadcasts a notification to all users who have `role: "user"`.
  ///
  /// Looks up recipient ids via the `profile_ids_by_role` RPC (a
  /// security-definer function) rather than selecting from `profiles`
  /// directly — RLS on `profiles` only exposes each user their own row, but
  /// any signed-in user must be able to fan a broadcast out to everyone.
  Future<void> broadcast(NotificationModel notification) async {
    try {
      final ids = await supabase.rpc(
        'profile_ids_by_role',
        params: {'p_role': AppConstants.roleUser},
      );
      final userIds = (ids as List).cast<String>();
      if (userIds.isEmpty) return;

      final rows = userIds.map((uid) {
        final itemNotif = notification.copyWith(
          notificationId: _uuid.v4(),
          createdAt: DateTime.now(),
        );
        return {
          'id': itemNotif.notificationId,
          'userId': uid,
          ...itemNotif.toMap(),
        };
      }).toList();

      await supabase.from(DbTables.notifications).insert(rows);
    } catch (e) {
      throw 'Broadcast failed: ${e.toString()}';
    }
  }

  /// Notifies every admin account (`role == "admin"`). Mirrors [broadcast]'s
  /// bulk-insert pattern but targets admins instead of regular users —
  /// used when a user reports a bin as full so admins can review it.
  Future<void> notifyAdmins(NotificationModel notification) async {
    try {
      final ids = await supabase.rpc(
        'profile_ids_by_role',
        params: {'p_role': AppConstants.roleAdmin},
      );
      final adminIds = (ids as List).cast<String>();
      if (adminIds.isEmpty) return;

      final rows = adminIds.map((uid) {
        final itemNotif = notification.copyWith(
          notificationId: _uuid.v4(),
          createdAt: DateTime.now(),
        );
        return {
          'id': itemNotif.notificationId,
          'userId': uid,
          ...itemNotif.toMap(),
        };
      }).toList();

      await supabase.from(DbTables.notifications).insert(rows);
    } catch (e) {
      throw 'Failed to notify admins: ${e.toString()}';
    }
  }

  /// Notifies only the users physically near a given point — used when a bin
  /// is confirmed Full, so the alert reaches the people who might be about to
  /// walk up to it rather than everyone on campus.
  ///
  /// Users are skipped when they have no recorded position, or when their last
  /// known position is older than [maxLocationAge] (a day-old fix is not
  /// evidence of where somebody is now). Each written row is turned into a
  /// device push by that user's own notifications observer.
  Future<void> notifyUsersNearLocation(
    double latitude,
    double longitude,
    NotificationModel notification, {
    double radiusMetres = nearbyRadiusMetres,
    Duration maxLocationAge = const Duration(hours: 24),
  }) async {
    try {
      final result = await supabase.rpc(
        'profiles_for_proximity',
        params: {'p_role': AppConstants.roleUser},
      );
      final users = (result as List).cast<Map<String, dynamic>>();

      final now = DateTime.now();
      final nearbyUserIds = <String>[];

      for (final data in users) {
        final lat = (data['lastLat'] as num?)?.toDouble();
        final lng = (data['lastLng'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;

        final lastLocationAt = AppDateUtils.parseDateTime(
          data['lastLocationAt'],
        );
        if (lastLocationAt == null) continue;
        if (now.difference(lastLocationAt) > maxLocationAge) continue;

        final distance = GeofenceUtils.distanceBetweenMetres(
          latitude,
          longitude,
          lat,
          lng,
        );
        if (distance <= radiusMetres) {
          nearbyUserIds.add(data['id'] as String);
        }
      }

      if (nearbyUserIds.isEmpty) {
        print(
          'NotificationService: No users within ${radiusMetres}m of the target location.',
        );
        return;
      }

      final rows = nearbyUserIds.map((uid) {
        final itemNotif = notification.copyWith(
          notificationId: _uuid.v4(),
          createdAt: DateTime.now(),
        );
        return {
          'id': itemNotif.notificationId,
          'userId': uid,
          ...itemNotif.toMap(),
        };
      }).toList();

      await supabase.from(DbTables.notifications).insert(rows);
      print(
        'NotificationService: Notified ${nearbyUserIds.length} nearby user(s).',
      );
    } catch (e) {
      throw 'Failed to notify nearby users: ${e.toString()}';
    }
  }

  /// Streams notifications for a specific user, ordered by createdAt descending.
  Stream<List<NotificationModel>> streamNotifications(String uid) {
    return supabase
        .from(DbTables.notifications)
        .stream(primaryKey: ['id'])
        .eq('userId', uid)
        .order('createdAt', ascending: false)
        .map((rows) {
          return rows
              .map((row) => NotificationModel.fromMap(row, row['id'] as String))
              .toList();
        });
  }

  /// Streams the count of unread notifications for a specific user.
  Stream<int> streamUnreadCount(String uid) {
    return supabase
        .from(DbTables.notifications)
        .stream(primaryKey: ['id'])
        .eq('userId', uid)
        .map((rows) => rows.where((row) => row['isRead'] == false).length);
  }

  /// Marks a specific notification as read.
  Future<void> markAsRead(String uid, String notificationId) async {
    try {
      await supabase
          .from(DbTables.notifications)
          .update({'isRead': true})
          .eq('id', notificationId);
    } catch (e) {
      throw 'Failed to mark notification as read: ${e.toString()}';
    }
  }

  /// Marks all notifications for a specific user as read.
  Future<void> markAllAsRead(String uid) async {
    try {
      await supabase
          .from(DbTables.notifications)
          .update({'isRead': true})
          .eq('userId', uid)
          .eq('isRead', false);
    } catch (e) {
      throw 'Failed to mark all notifications as read: ${e.toString()}';
    }
  }

  /// Deletes a specific notification.
  Future<void> deleteNotification(String uid, String notificationId) async {
    try {
      await supabase
          .from(DbTables.notifications)
          .delete()
          .eq('id', notificationId);
    } catch (e) {
      throw 'Failed to delete notification: ${e.toString()}';
    }
  }
}
