import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/shared_widgets.dart';
import '../auth/login_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_manage_screen.dart';
import 'admin_broadcast_screen.dart';
import 'admin_debug_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => AdminShellState();
}

class AdminShellState extends State<AdminShell> {
  int _currentIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void setTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      AdminDashboardScreen(
        onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      AdminReportsScreen(
        onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      AdminManageScreen(
        onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      AdminBroadcastScreen(
        onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      AdminDebugScreen(
        onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
    ];
  }

  void _confirmLogout(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return const ConfirmDialog(
          title: 'LOG OUT',
          content: 'Are you sure you want to sign out of the Admin Panel?',
          confirmText: 'Log Out',
          cancelText: 'Stay',
          isDestructive: true,
        );
      },
    );

    if (confirm == true) {
      if (context.mounted) {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.signOut();
        if (context.mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const LoginScreen()),
            (route) => false,
          );
        }
      }
    }
  }

  Widget _buildDrawerHeader(BuildContext context, dynamic user) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 24,
        bottom: 16,
        left: 20,
        right: 20,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, AppColors.primary],
        ),
        borderRadius: const BorderRadius.only(bottomRight: Radius.circular(28)),
        boxShadow: AppSpacing.shadowHeader(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar(
                photoUrl: user?.photoUrl,
                fullName: user?.fullName ?? 'Admin User',
                radius: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.fullName ?? 'Admin User',
                      style: AppTextStyles.h3.copyWith(
                        color: Colors.white,
                        fontSize: 18,
                      ),
                      softWrap: true,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user?.email ?? 'admin@polyclean.com',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(AppSpacing.tileRadius),
            ),
            child: Text(
              'ADMIN PANEL CONTROL',
              style: AppTextStyles.eyebrow.copyWith(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem({
    required int index,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _currentIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.tileRadius),
        ),
        selected: isSelected,
        selectedTileColor: AppColors.primarySurface,
        leading: Icon(
          icon,
          color: isSelected ? AppColors.primary : AppColors.muted,
          size: 22,
        ),
        title: Text(
          title,
          style: AppTextStyles.bodyLarge.copyWith(
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? AppColors.primary : AppColors.ink,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: AppTextStyles.bodyMediumMuted.copyWith(fontSize: 11),
        ),
        onTap: () {
          setState(() {
            _currentIndex = index;
          });
          _scaffoldKey.currentState?.closeDrawer();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: Drawer(
        backgroundColor: AppColors.background,
        child: Column(
          children: [
            _buildDrawerHeader(context, user),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildDrawerItem(
                    index: 0,
                    icon: Icons.dashboard_rounded,
                    title: 'Dashboard',
                    subtitle: 'Overview of reports and statistics',
                  ),
                  _buildDrawerItem(
                    index: 1,
                    icon: Icons.assignment_rounded,
                    title: 'Manage Reports',
                    subtitle: 'Dispatch crew and update reports',
                  ),
                  _buildDrawerItem(
                    index: 2,
                    icon: Icons.settings_suggest_rounded,
                    title: 'System Operations',
                    subtitle: 'Configure campus bins & schedules',
                  ),
                  _buildDrawerItem(
                    index: 3,
                    icon: Icons.campaign_rounded,
                    title: 'System Broadcast',
                    subtitle: 'Send campus-wide announcements',
                  ),
                  _buildDrawerItem(
                    index: 4,
                    icon: Icons.satellite_alt_rounded,
                    title: 'Geofencing Debug',
                    subtitle: 'Monitor coordinates and telemetry',
                  ),
                  const Divider(
                    color: AppColors.border,
                    height: 16,
                    indent: 20,
                    endIndent: 20,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.tileRadius,
                        ),
                      ),
                      leading: const Icon(
                        Icons.logout_rounded,
                        color: AppColors.danger,
                        size: 22,
                      ),
                      title: Text(
                        'Logout',
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: AppColors.danger,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        'Sign out of admin session',
                        style: AppTextStyles.bodyMediumMuted.copyWith(
                          fontSize: 11,
                        ),
                      ),
                      onTap: () {
                        _scaffoldKey.currentState?.closeDrawer();
                        _confirmLogout(context);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: IndexedStack(index: _currentIndex, children: _screens),
    );
  }
}
