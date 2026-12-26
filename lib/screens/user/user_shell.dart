import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_spacing.dart';
import 'user_home_screen.dart';
import 'user_report_screen.dart';
import 'user_bins_screen.dart';
import 'user_profile_screen.dart';

class UserShell extends StatefulWidget {
  const UserShell({super.key});

  @override
  State<UserShell> createState() => UserShellState();
}

class UserShellState extends State<UserShell> {
  int _currentIndex = 0;

  void setTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  final List<Widget> _screens = [
    const UserHomeScreen(),
    const UserReportScreen(),
    const UserBinsScreen(),
    const UserProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: user == null
          ? const SizedBox.shrink()
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppSpacing.shadowFloating,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(
                      0,
                      Icons.home_rounded,
                      Icons.home_outlined,
                      'Home',
                    ),
                    _buildNavItem(
                      1,
                      Icons.add_photo_alternate_rounded,
                      Icons.add_photo_alternate_outlined,
                      'Report',
                    ),
                    _buildNavItem(
                      2,
                      Icons.delete_outline_rounded,
                      Icons.delete_rounded,
                      'Bins',
                    ),
                    _buildNavItem(
                      3,
                      Icons.person_rounded,
                      Icons.person_outline_rounded,
                      'Profile',
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildNavItem(
    int index,
    IconData activeIcon,
    IconData inactiveIcon,
    String label,
  ) {
    final isSelected = _currentIndex == index;
    final themeColor = isSelected ? AppColors.primary : AppColors.muted;

    Widget iconWidget = Icon(
      isSelected ? activeIcon : inactiveIcon,
      color: themeColor,
      size: 20,
    );

    // Unread count is shown on the notification bell in the Home screen's
    // app bar and on the system tray push — not duplicated here too.

    return GestureDetector(
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: isSelected
            ? BoxDecoration(
                color: AppColors.primarySurface,
                borderRadius: BorderRadius.circular(AppSpacing.tileRadius),
              )
            : const BoxDecoration(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget,
            const SizedBox(height: 2),
            Text(
              label,
              style: isSelected
                  ? AppTextStyles.eyebrow.copyWith(
                      color: AppColors.primary,
                      fontSize: AppColors.sizeEyebrow,
                      fontWeight: FontWeight.bold,
                    )
                  : AppTextStyles.eyebrow.copyWith(
                      color: AppColors.muted,
                      fontSize: AppColors.sizeEyebrow,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
