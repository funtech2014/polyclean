import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../core/constants/app_constants.dart';
import '../models/user_model.dart';
import 'auth_service.dart';

/// Pure service responsible for bootstrapping the app and ensuring an admin exists.
class AdminBootstrapService {
  final AuthService _authService;

  AdminBootstrapService(this._authService);

  /// Performs initialization on every app launch.
  /// 1. Ensures a default campus polygon exists.
  /// 2. Ensures at least one administrator account exists in Supabase Auth/profiles.
  /// Does not disrupt active sessions. Wraps everything in try-catch to prevent startup crashes.
  Future<void> bootstrap() async {
    try {
      print('AdminBootstrapService: Running bootstrap sequence...');

      try {
        await _bootstrapDefaultCampus();
      } catch (e) {
        print(
          'AdminBootstrapService Warning: Failed to bootstrap default campus: $e',
        );
      }

      // 2. Query users where role == admin, via a security-definer RPC since
      // RLS on `profiles` otherwise only lets an (often not-yet-signed-in)
      // caller see their own row.
      List<String> adminIds;
      try {
        final result = await supabase.rpc(
          'profile_ids_by_role',
          params: {'p_role': AppConstants.roleAdmin},
        );
        adminIds = (result as List).cast<String>();
      } catch (e) {
        print('AdminBootstrapService: Error checking admin existence: $e');
        return; // Halt boot if the check fails
      }

      // 3. If admin is found, do nothing and return
      if (adminIds.isNotEmpty) {
        print('AdminBootstrapService: Admin user verified. Ready.');
        return;
      }

      // 4. Admin not found. Check if somebody is already signed in
      final currentUser = supabase.auth.currentUser;
      if (currentUser != null) {
        print(
          'AdminBootstrapService: Admin row is missing, but a user is already signed in (${currentUser.email}). '
          'Skipping default admin creation to prevent sign-out of active session.',
        );
        return;
      }

      // 5. Admin missing and nobody is signed in, create the default admin account
      const String adminEmail = 'polyclean@admin.com';
      const String adminPassword = 'polyclean';

      try {
        print('AdminBootstrapService: Creating default admin account...');
        final response = await supabase.auth.signUp(
          email: adminEmail,
          password: adminPassword,
        );
        final uid = response.user?.id;
        if (uid == null) throw 'Sign up did not return a user.';
        await _writeAdminDocument(uid, adminEmail);
        print(
          'AdminBootstrapService: Default admin account created successfully.',
        );
      } on AuthException catch (e) {
        // 6. If email is already in use, Auth exists but the profile row is missing. Repair it.
        if (e.message.toLowerCase().contains('already registered')) {
          print(
            'AdminBootstrapService: Admin Auth account exists but profile row is missing. Repairing...',
          );
          try {
            final response = await supabase.auth.signInWithPassword(
              email: adminEmail,
              password: adminPassword,
            );
            final uid = response.user?.id;
            if (uid != null) {
              await _writeAdminDocument(uid, adminEmail);
              print('AdminBootstrapService: Admin row repair completed.');
            }
          } catch (innerErr) {
            print(
              'AdminBootstrapService: Error repairing admin row: $innerErr',
            );
          }
        } else {
          print(
            'AdminBootstrapService: AuthException creating admin: ${e.message}',
          );
        }
      } catch (e) {
        print('AdminBootstrapService: Failed to create default admin: $e');
      } finally {
        // Unconditionally sign out so the app starts clean on the login screen
        await _authService.signOut();
        print('AdminBootstrapService: Signed out default admin session.');
      }
    } catch (e) {
      // 7. Bootstrap failure logs and returns; must never block app start
      print(
        'AdminBootstrapService: Critical bootstrap exception caught (tolerated): $e',
      );
    }
  }

  /// Helper to write the default administrator profile row.
  Future<void> _writeAdminDocument(String uid, String email) async {
    final adminUser = UserModel(
      uid: uid,
      fullName: 'PolyClean Administrator',
      email: email,
      phone: '',
      matricOrStaffId: 'ADMIN-001',
      role: AppConstants.roleAdmin,
      photoUrl: null,
      isActive: true,
      fcmToken: null,
      lastSeenAt: DateTime.now(),
      createdAt: DateTime.now(),
    );
    await supabase.from(DbTables.profiles).upsert({
      'id': uid,
      ...adminUser.toMap(),
    });
  }

  /// Bootstraps default campus data if none exists. Runs via a
  /// security-definer RPC because this can fire before anyone (even the
  /// about-to-be-created default admin) is signed in, when RLS would
  /// otherwise reject a direct insert into `campuses`.
  Future<void> _bootstrapDefaultCampus() async {
    try {
      await supabase.rpc('bootstrap_default_campus');
    } catch (e) {
      print(
        'AdminBootstrapService Warning: Failed to bootstrap default campus: $e',
      );
    }
  }
}
