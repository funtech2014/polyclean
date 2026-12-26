import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/date_utils.dart';
import '../models/user_model.dart';

/// Pure service handling authentication and user profile operations.
class AuthService {
  final GoTrueClient _auth = supabase.auth;

  /// Stream of user authentication state changes.
  Stream<User?> get authStateChanges =>
      _auth.onAuthStateChange.map((state) => state.session?.user);

  /// Gets the currently authenticated Supabase User (if any).
  User? get currentUser => _auth.currentUser;

  /// Signs in a user using email and password.
  /// Throws user-friendly messages on failure.
  Future<AuthResponse> signIn(String email, String password) async {
    try {
      return await _auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      throw _mapAuthException(e);
    }
  }

  /// Signs up a user, creating their Auth credential and initial profile row.
  /// Sets initial role to "user". Throws user-friendly messages on failure.
  Future<UserModel> signUp({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    required String matricOrStaffId,
    String? department,
    String? fcmToken,
  }) async {
    try {
      final response = await _auth.signUp(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw 'Sign up failed: no user was returned.';
      }
      final uid = user.id;

      final newUser = UserModel(
        uid: uid,
        fullName: fullName.trim(),
        email: email.trim(),
        phone: phone.trim(),
        matricOrStaffId: matricOrStaffId.trim().toUpperCase(),
        department: department?.trim(),
        role: AppConstants.roleUser,
        photoUrl: null,
        isActive: true,
        fcmToken: fcmToken,
        // Populated directly here (not via the append_fcm_token RPC) because
        // sign-up deliberately skips the auth-state listener's
        // _registerFcmToken call — otherwise a brand-new account couldn't
        // receive push until its second session.
        fcmTokens: fcmToken != null && fcmToken.isNotEmpty ? [fcmToken] : null,
        lastSeenAt: DateTime.now(),
        createdAt: DateTime.now(),
      );

      await supabase.from(DbTables.profiles).insert({
        'id': uid,
        ...newUser.toMap(),
      });
      return newUser;
    } catch (e) {
      throw _mapAuthException(e);
    }
  }

  /// Logs out the currently signed-in user.
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw 'Sign out failed: ${e.toString()}';
    }
  }

  /// Triggers a password reset email.
  Future<void> resetPassword(String email) async {
    try {
      await _auth.resetPasswordForEmail(email.trim());
    } catch (e) {
      throw _mapAuthException(e);
    }
  }

  /// Fetches the profile row of the currently signed-in user.
  /// Returns null if no user is signed in or profile does not exist.
  Future<UserModel?> getCurrentUserProfile() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;

      final data = await supabase
          .from(DbTables.profiles)
          .select()
          .eq('id', user.id)
          .maybeSingle();
      if (data == null) return null;
      return UserModel.fromMap(data, user.id);
    } catch (e) {
      throw 'Failed to fetch user profile: ${e.toString()}';
    }
  }

  /// Updates the FCM Push Token and last seen timestamp of a user's profile row.
  Future<void> updateUserFcmToken(String uid, String? token) async {
    try {
      await supabase
          .from(DbTables.profiles)
          .update({
            'fcmToken': token,
            'lastSeenAt': AppDateUtils.serverTimestamp(),
          })
          .eq('id', uid);
      if (token != null && token.isNotEmpty) {
        await supabase.rpc(
          'append_fcm_token',
          params: {'p_user_id': uid, 'p_token': token},
        );
      }
    } catch (e) {
      // Log warning to console, do not crash or throw back to user
      print('Warning: Failed to update FCM token for user $uid: $e');
    }
  }

  /// Removes the active FCM token from the user's fcmTokens array on sign out.
  Future<void> removeUserFcmToken(String uid, String token) async {
    try {
      await supabase.rpc(
        'remove_fcm_token',
        params: {'p_user_id': uid, 'p_token': token},
      );
    } catch (e) {
      print(
        'Warning: Failed to remove FCM token for user $uid on sign out: $e',
      );
    }
  }

  /// Updates profile details (fullName, phone, gender, department) in the profiles table.
  Future<void> updateUserProfileDetails({
    required String uid,
    required String fullName,
    required String phone,
    String? gender,
    String? department,
  }) async {
    try {
      await supabase
          .from(DbTables.profiles)
          .update({
            'fullName': fullName.trim(),
            'phone': phone.trim(),
            'gender': gender,
            'department': department,
            'updatedAt': AppDateUtils.serverTimestamp(),
          })
          .eq('id', uid);
    } catch (e) {
      throw 'Failed to update profile details: ${e.toString()}';
    }
  }

  /// Updates the user's profile photo URL in the profiles table.
  Future<void> updateUserProfilePhoto(String uid, String? photoUrl) async {
    try {
      await supabase
          .from(DbTables.profiles)
          .update({
            'photoUrl': photoUrl,
            'updatedAt': AppDateUtils.serverTimestamp(),
          })
          .eq('id', uid);
    } catch (e) {
      throw 'Failed to update profile picture: ${e.toString()}';
    }
  }

  /// Updates background location granted setting in the profiles table.
  Future<void> updateBackgroundLocationSetting(String uid, bool granted) async {
    try {
      await supabase
          .from(DbTables.profiles)
          .update({
            'backgroundLocationGranted': granted,
            'updatedAt': AppDateUtils.serverTimestamp(),
          })
          .eq('id', uid);
    } catch (e) {
      throw 'Failed to update location preference: ${e.toString()}';
    }
  }

  /// Updates daily reminders setting in the profiles table.
  Future<void> updateDailyRemindersSetting(String uid, bool enabled) async {
    try {
      await supabase
          .from(DbTables.profiles)
          .update({
            'dailyRemindersOn': enabled,
            'updatedAt': AppDateUtils.serverTimestamp(),
          })
          .eq('id', uid);
    } catch (e) {
      throw 'Failed to update reminder preference: ${e.toString()}';
    }
  }

  /// Maps a Supabase Auth Exception to a friendly human message.
  String _mapAuthException(dynamic e) {
    if (e is AuthException) {
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return 'Incorrect email or password. Please verify and try again.';
      }
      if (msg.contains('user already registered') ||
          msg.contains('already registered')) {
        return 'That email is already registered. Try logging in instead.';
      }
      if (msg.contains('password should be at least') ||
          msg.contains('weak password')) {
        return 'The password provided is too weak. Please use at least 6 characters.';
      }
      if (msg.contains('unable to validate email') ||
          msg.contains('invalid email')) {
        return 'The email address is invalid.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Please confirm your email before signing in.';
      }
      if (msg.contains('network')) {
        return 'Network error. Please check your internet connection.';
      }
      return e.message;
    }
    return e.toString();
  }
}
