import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/push_notification_service.dart';

/// Provider managing authentication state, active sessions, and user roles.
class AuthProvider extends ChangeNotifier {
  final AuthService _authService;

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isLoggedIn = false;
  bool _isSigningUp = false;
  bool _isInitialized = false;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<String>? _fcmSubscription;

  AuthProvider(this._authService) {
    _authSubscription = _authService.authStateChanges.listen(
      _onAuthStateChanged,
    );
  }

  // Getters
  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _isLoggedIn;
  bool get isAdmin => _currentUser?.role == 'admin';

  /// Wraps AuthService login. Sets loading/error states and notifies listeners.
  Future<void> signIn(String email, String password) async {
    _setLoading(true);
    _clearError();
    try {
      final response = await _authService.signIn(email, password);
      final user = response.user;
      if (user != null) {
        // Trigger manual token check and registration
        await _registerFcmToken(user.id);
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  /// Wraps AuthService signUp. Writes role: "user" profile and updates states.
  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String matricOrStaffId,
    String? department,
  }) async {
    _isSigningUp = true;
    _setLoading(true);
    _clearError();
    try {
      final fcmToken = await FirebaseMessaging.instance.getToken().catchError(
        (_) => null,
      );
      _currentUser = await _authService.signUp(
        fullName: fullName,
        email: email,
        password: password,
        phone: phone,
        matricOrStaffId: matricOrStaffId,
        department: department,
        fcmToken: fcmToken,
      );
      _isLoggedIn = true;

      if (_currentUser != null) {
        _listenToFcmTokenRefresh(_currentUser!.uid);
        PushNotificationService().initialize(
          _currentUser!.uid,
          _currentUser!.role,
        );
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _isSigningUp = false;
      _setLoading(false);
    }
  }

  /// Logs out the user. Only does the work that must happen *before* the auth
  /// session ends here — removing the FCM token needs the still-authenticated
  /// session for its database write. Everything else (cancelling push
  /// subscriptions and the FCM listener, tearing down the background worker,
  /// resetting state) is handled by [_onAuthStateChanged] once `signOut()`
  /// below emits the sign-out event. Doing it in both places previously fired
  /// two overlapping Workmanager/platform-channel teardowns in the same frame
  /// as the shell disposal, stalling the main thread into an ANR.
  Future<void> signOut() async {
    _setLoading(true);
    _clearError();
    try {
      // Clean up the active FCM token from the database list before logging out
      final uid = _currentUser?.uid;
      if (uid != null) {
        try {
          final token = await FirebaseMessaging.instance.getToken().catchError(
            (_) => null,
          );
          if (token != null && token.isNotEmpty) {
            await _authService.removeUserFcmToken(uid, token);
          }
        } catch (_) {}
      }

      await _authService.signOut();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  /// Wraps AuthService reset password.
  Future<void> resetPassword(String email) async {
    _setLoading(true);
    _clearError();
    try {
      await _authService.resetPassword(email);
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  /// Fetches and re-syncs the current user profile from the database.
  Future<void> reloadUserProfile() async {
    if (!_isLoggedIn) return;
    try {
      final updatedProfile = await _authService.getCurrentUserProfile();
      if (updatedProfile != null) {
        _currentUser = updatedProfile;
        notifyListeners();
      }
    } catch (e) {
      print('Warning: Failed to reload user profile: $e');
    }
  }

  /// Updates user profile text information. Saves, reloads locally, and notifies.
  Future<void> updateProfileDetails({
    required String fullName,
    required String phone,
    String? gender,
    String? department,
  }) async {
    final uid = _currentUser?.uid;
    if (uid == null) return;
    _setLoading(true);
    _clearError();
    try {
      await _authService.updateUserProfileDetails(
        uid: uid,
        fullName: fullName,
        phone: phone,
        gender: gender,
        department: department,
      );
      await reloadUserProfile();
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Updates user profile picture and syncs locally.
  Future<void> updateProfilePhoto(String? photoUrl) async {
    final uid = _currentUser?.uid;
    if (uid == null) return;
    _setLoading(true);
    _clearError();
    try {
      await _authService.updateUserProfilePhoto(uid, photoUrl);
      await reloadUserProfile();
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Toggles and syncs background location setting.
  Future<void> toggleBackgroundLocationSetting(bool value) async {
    final uid = _currentUser?.uid;
    if (uid == null) return;
    try {
      await _authService.updateBackgroundLocationSetting(uid, value);
      await LocationService().syncBackgroundWorker(value);
      await reloadUserProfile();
    } catch (e) {
      print('Warning: Failed to toggle background location settings: $e');
      rethrow;
    }
  }

  /// Toggles and syncs daily reminder triggers setting.
  Future<void> toggleDailyRemindersSetting(bool value) async {
    final uid = _currentUser?.uid;
    if (uid == null) return;
    try {
      await _authService.updateDailyRemindersSetting(uid, value);
      await reloadUserProfile();
    } catch (e) {
      print('Warning: Failed to toggle daily reminders settings: $e');
      rethrow;
    }
  }

  /// Reacts to Supabase Auth stream changes.
  /// Automatically fetches profile on login, handles FCM configuration, and manages transitions.
  Future<void> _onAuthStateChanged(User? authUser) async {
    _setLoading(true);
    _clearError();
    try {
      if (authUser == null) {
        PushNotificationService().cancelAllSubscriptions();
        _currentUser = null;
        _isLoggedIn = false;
        _fcmSubscription?.cancel();
        _fcmSubscription = null;
        await LocationService().syncBackgroundWorker(false);
        notifyListeners();
      } else {
        if (_isSigningUp) {
          // If we are currently signing up, ignore this auth state change
          // because the profile row is still being created.
          return;
        }
        _currentUser = await _authService.getCurrentUserProfile();
        if (_currentUser != null) {
          _isLoggedIn = true;
          _listenToFcmTokenRefresh(authUser.id);
          await _registerFcmToken(authUser.id);
          await LocationService().syncBackgroundWorker(true);
          PushNotificationService().initialize(
            _currentUser!.uid,
            _currentUser!.role,
          );
        } else {
          // If auth exists but profile doesn't, logout to login screen
          _isLoggedIn = false;
          _authService.signOut();
        }
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _isInitialized = true;
      _setLoading(false);
    }
  }

  /// Registers or updates the FCM push token in the database.
  Future<void> _registerFcmToken(String uid) async {
    try {
      final token = await FirebaseMessaging.instance.getToken().catchError(
        (_) => null,
      );
      if (token != null && token != _currentUser?.fcmToken) {
        await _authService.updateUserFcmToken(uid, token);
        if (_currentUser != null) {
          _currentUser = _currentUser!.copyWith(
            fcmToken: token,
            lastSeenAt: DateTime.now(),
          );
          notifyListeners();
        }
      }
    } catch (e) {
      print('Warning: Failed to retrieve or register token: $e');
    }
  }

  /// Subscribes to FCM token refresh events and updates the database profile accordingly.
  void _listenToFcmTokenRefresh(String uid) {
    _fcmSubscription?.cancel();
    _fcmSubscription = FirebaseMessaging.instance.onTokenRefresh.listen((
      newToken,
    ) async {
      await _authService.updateUserFcmToken(uid, newToken);
      if (_currentUser != null && _currentUser!.uid == uid) {
        _currentUser = _currentUser!.copyWith(
          fcmToken: newToken,
          lastSeenAt: DateTime.now(),
        );
        notifyListeners();
      }
    });
  }

  // State manipulation helpers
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

  @override
  void dispose() {
    _authSubscription?.cancel();
    _fcmSubscription?.cancel();
    super.dispose();
  }
}
