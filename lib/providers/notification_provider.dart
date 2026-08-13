import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';

/// Provider managing active notifications, badges, and system broadcast operations.
class NotificationProvider extends ChangeNotifier {
  final NotificationService _notificationService;

  bool _isLoading = false;
  String? _errorMessage;

  NotificationProvider(this._notificationService);

  // Getters
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Exposes the stream of active notifications for a specific user.
  Stream<List<NotificationModel>> streamNotifications(String uid) {
    return _notificationService.streamNotifications(uid);
  }

  /// Streams the total count of unread notifications for tab badges.
  Stream<int> streamUnreadCount(String uid) {
    return _notificationService.streamUnreadCount(uid);
  }

  /// Dispatches a notification to an individual user.
  Future<void> sendToUser(String uid, NotificationModel notification) async {
    _setLoading(true);
    _clearError();
    try {
      await _notificationService.sendToUser(uid, notification);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Broadcasts a system alert to all registered students and staff.
  Future<void> broadcast(NotificationModel notification) async {
    _setLoading(true);
    _clearError();
    try {
      await _notificationService.broadcast(notification);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Notifies every admin account — used when a user reports a bin as full.
  Future<void> notifyAdmins(NotificationModel notification) async {
    _setLoading(true);
    _clearError();
    try {
      await _notificationService.notifyAdmins(notification);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Marks a specific alert as read.
  Future<void> markAsRead(String uid, String notificationId) async {
    _setLoading(true);
    _clearError();
    try {
      await _notificationService.markAsRead(uid, notificationId);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Marks all alerts for a user as read.
  Future<void> markAllAsRead(String uid) async {
    _setLoading(true);
    _clearError();
    try {
      await _notificationService.markAllAsRead(uid);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Deletes a specific alert.
  Future<void> deleteNotification(String uid, String notificationId) async {
    _setLoading(true);
    _clearError();
    try {
      await _notificationService.deleteNotification(uid, notificationId);
    } catch (e) {
      _setError(e.toString());
      rethrow;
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
