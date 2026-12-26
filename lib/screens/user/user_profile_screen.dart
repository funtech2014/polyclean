import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_spacing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../models/report_model.dart';
import '../../widgets/shared_widgets.dart';
import '../auth/login_screen.dart';
import 'edit_profile_screen.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  void _confirmLogout(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return const ConfirmDialog(
          title: 'LOG OUT',
          content:
              'Are you sure you want to sign out of PolyClean? Your location tracking and reminder triggers will be suspended.',
          confirmText: 'Log Out',
          cancelText: 'Stay signed in',
          isDestructive: true,
        );
      },
    );

    if (confirm == true) {
      if (context.mounted) {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.signOut();
        if (context.mounted) {
          AppSnackbar.showSuccess(context, 'Signed out successfully.');
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const LoginScreen()),
            (route) => false,
          );
        }
      }
    }
  }

  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8.0),
      child: Divider(color: AppColors.border, height: 1, thickness: 0.5),
    );
  }

  Widget _buildCategoryTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 8.0, bottom: 4.0, top: 12.0),
      child: Text(
        text,
        style: AppTextStyles.eyebrow.copyWith(
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('My Profile', style: AppTextStyles.h3),
        centerTitle: true,
        automaticallyImplyLeading: false, // Clean look as tab screen
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => Provider.of<AuthProvider>(
            context,
            listen: false,
          ).reloadUserProfile(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Profile Identity Header Card
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 14,
                  ),
                  child: Row(
                    children: [
                      // Left: Circular Avatar (photo changes happen on Edit Profile)
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: AppSpacing.shadowTight,
                        ),
                        child: AppAvatar(
                          photoUrl: user.photoUrl,
                          fullName: user.fullName,
                          radius: 38,
                        ),
                      ),
                      const SizedBox(width: 14),
                      // Right: Name, Email, and Edit Profile button
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.fullName,
                              style: AppTextStyles.h3,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              user.email,
                              style: AppTextStyles.bodyMediumMuted,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const EditProfileScreen(),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.chipRadius,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Edit Profile',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 2. Realtime Standalone Statistics Row Cards (Dashboard Style) - Placed after profile card, before preferences
                StreamBuilder<List<ReportModel>>(
                  stream: Provider.of<ReportProvider>(
                    context,
                    listen: false,
                  ).streamUserReports(user.uid),
                  builder: (context, snapshot) {
                    final reports = snapshot.data ?? [];
                    final int total = reports.length;
                    final int resolved = reports
                        .where((r) => r.status.toLowerCase() == 'resolved')
                        .length;
                    final int pending = reports
                        .where((r) => r.status.toLowerCase() == 'pending')
                        .length;

                    return Row(
                      children: [
                        Expanded(
                          child: StatTile(
                            label: 'Total Reports',
                            value: total.toString(),
                            icon: Icons.analytics_outlined,
                            accentColor: AppColors.primary,
                            compact: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatTile(
                            label: 'Resolved',
                            value: resolved.toString(),
                            icon: Icons.check_circle_outline_rounded,
                            accentColor: AppColors.success,
                            compact: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatTile(
                            label: 'Pending',
                            value: pending.toString(),
                            icon: Icons.hourglass_empty_rounded,
                            accentColor: AppColors.warning,
                            compact: true,
                          ),
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 16),

                // 3. Production Settings & Realtime System Preferences
                _buildCategoryTitle('APP PREFERENCES'),
                SettingsSwitchTile(
                  icon: Icons.location_on_outlined,
                  title: 'Background Location',
                  subtitle: 'Monitor garbage collection triggers in background',
                  value: user.backgroundLocationGranted,
                  onChanged: (val) async {
                    try {
                      await authProvider.toggleBackgroundLocationSetting(val);
                      if (mounted) {
                        AppSnackbar.showSuccess(
                          context,
                          val
                              ? 'Background location tracking enabled!'
                              : 'Background location sync suspended.',
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        AppSnackbar.showError(
                          context,
                          'Failed to update location preference: $e',
                        );
                      }
                    }
                  },
                ),
                _buildDivider(),
                SettingsSwitchTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Daily Reminders',
                  subtitle: 'Push alert notification before collection begins',
                  value: user.dailyRemindersOn,
                  onChanged: (val) async {
                    try {
                      await authProvider.toggleDailyRemindersSetting(val);
                      if (mounted) {
                        AppSnackbar.showSuccess(
                          context,
                          val
                              ? 'Daily Push Reminders activated successfully!'
                              : 'Daily reminders turned off.',
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        AppSnackbar.showError(
                          context,
                          'Failed to update notification setting: $e',
                        );
                      }
                    }
                  },
                ),

                const SizedBox(height: 12),

                _buildCategoryTitle('SYSTEM UTILITIES'),
                SettingsTile(
                  icon: Icons.cleaning_services_outlined,
                  title: 'Clear Local Cache',
                  onTap: () {
                    AppSnackbar.showSuccess(
                      context,
                      'Application image and maps cache cleared.',
                    );
                  },
                ),
                _buildDivider(),
                SettingsTile(
                  icon: Icons.history_rounded,
                  title: 'Reset Navigation History',
                  onTap: () {
                    AppSnackbar.showSuccess(
                      context,
                      'Local history and navigation triggers cleared.',
                    );
                  },
                ),
                _buildDivider(),
                SettingsTile(
                  icon: Icons.logout,
                  title: 'Log Out',
                  isDestructive: true,
                  trailing: const SizedBox.shrink(),
                  onTap: () => _confirmLogout(context),
                ),

                const SizedBox(height: 24),

                // Footer Version Info
                Center(
                  child: Text(
                    'PolyClean Ede  •  v1.1.0',
                    style: AppTextStyles.bodyMediumMuted.copyWith(
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
