import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_spacing.dart';

enum OnboardingPageType { notification, foregroundLocation, backgroundLocation }

typedef PendingPermissions = ({
  List<OnboardingPageType> pages,
  PermissionStatus notif,
  PermissionStatus foreground,
  PermissionStatus background,
});

class PermissionOnboardingScreen extends StatefulWidget {
  final VoidCallback onOnboardingComplete;
  final PendingPermissions? initialPermissions;

  const PermissionOnboardingScreen({
    super.key,
    required this.onOnboardingComplete,
    this.initialPermissions,
  });

  /// Checks current permission statuses and returns which onboarding pages
  /// still need to be shown. Callers can await this before navigating here
  /// so the screen never has to show its own loading state.
  static Future<PendingPermissions> resolvePendingPermissions() async {
    final notif = await Permission.notification.status;
    final fore = await Permission.location.status;
    final back = await Permission.locationAlways.status;

    final List<OnboardingPageType> pages = [];
    if (!notif.isGranted) {
      pages.add(OnboardingPageType.notification);
    }
    if (!fore.isGranted) {
      pages.add(OnboardingPageType.foregroundLocation);
    }
    if (!back.isGranted) {
      pages.add(OnboardingPageType.backgroundLocation);
    }
    return (pages: pages, notif: notif, foreground: fore, background: back);
  }

  @override
  State<PermissionOnboardingScreen> createState() =>
      _PermissionOnboardingScreenState();
}

class _PermissionOnboardingScreenState
    extends State<PermissionOnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Permission statuses
  PermissionStatus _notifStatus = PermissionStatus.denied;
  PermissionStatus _foregroundStatus = PermissionStatus.denied;
  PermissionStatus _backgroundStatus = PermissionStatus.denied;

  bool _isLoading = true;
  List<OnboardingPageType> _pagesToShow = [];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPermissions;
    if (initial != null) {
      // Already resolved by the caller (e.g. the login screen), so we can
      // render straight away with no loading flash.
      _pagesToShow = initial.pages;
      _notifStatus = initial.notif;
      _foregroundStatus = initial.foreground;
      _backgroundStatus = initial.background;
      _isLoading = false;
      if (_pagesToShow.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _completeOnboarding(),
        );
      }
    } else {
      _checkCurrentStatuses();
    }
  }

  Future<void> _checkCurrentStatuses() async {
    final result = await PermissionOnboardingScreen.resolvePendingPermissions();

    if (result.pages.isEmpty) {
      // If user has already granted all, skip immediately
      _completeOnboarding();
      return;
    }

    if (!mounted) return;
    setState(() {
      _notifStatus = result.notif;
      _foregroundStatus = result.foreground;
      _backgroundStatus = result.background;
      _pagesToShow = result.pages;
      _isLoading = false;
    });
  }

  Future<void> _requestNotificationPermission() async {
    final status = await Permission.notification.request();
    setState(() {
      _notifStatus = status;
    });
    if (status.isGranted) {
      _nextPage();
    }
  }

  Future<void> _requestForegroundLocation() async {
    final status = await Permission.location.request();
    setState(() {
      _foregroundStatus = status;
    });
    if (status.isGranted) {
      _nextPage();
    }
  }

  Future<void> _requestBackgroundLocation() async {
    // Requires foreground to be granted first
    if (!_foregroundStatus.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please grant foreground location permission first!'),
          backgroundColor: Colors.amber,
        ),
      );
      return;
    }
    final status = await Permission.locationAlways.request();
    setState(() {
      _backgroundStatus = status;
    });
    if (status.isGranted) {
      _completeOnboarding();
    }
  }

  void _nextPage() {
    if (_currentPage < _pagesToShow.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  Future<void> _completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_completed', true);
    // Sync background worker before exiting
    await LocationService().syncBackgroundWorker(true);
    widget.onOnboardingComplete();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Elegant ambient background gradients
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.08),
                    blurRadius: 100,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            right: -50,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryLight.withOpacity(0.06),
                    blurRadius: 100,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),

          // Main page view content
          SafeArea(
            child: Column(
              children: [
                // Top Progress indicator
                Padding(
                  padding: const EdgeInsets.only(
                    left: 24.0,
                    right: 24.0,
                    top: 16.0,
                    bottom: 8.0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'PolyClean Setup',
                        style: AppTextStyles.h3.copyWith(
                          color: AppColors.ink,
                          letterSpacing: 1.1,
                        ),
                      ),
                      Row(
                        children: List.generate(
                          _pagesToShow.length,
                          (index) => _buildDot(index),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (page) {
                      setState(() {
                        _currentPage = page;
                      });
                    },
                    physics:
                        const NeverScrollableScrollPhysics(), // Force deliberate buttons
                    children: _pagesToShow.map((type) {
                      switch (type) {
                        case OnboardingPageType.notification:
                          return _buildNotificationPage();
                        case OnboardingPageType.foregroundLocation:
                          return _buildForegroundLocationPage();
                        case OnboardingPageType.backgroundLocation:
                          return _buildBackgroundLocationPage();
                      }
                    }).toList(),
                  ),
                ),

                // Bottom actions
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 16.0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_currentPage > 0) ...[
                        TextButton(
                          onPressed: () {
                            _pageController.previousPage(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Text(
                            'Back',
                            style: AppTextStyles.bodyLarge.copyWith(
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 32),
                      ],
                      TextButton(
                        onPressed: _currentPage == _pagesToShow.length - 1
                            ? _completeOnboarding
                            : _nextPage,
                        child: Text(
                          _currentPage == _pagesToShow.length - 1
                              ? 'Skip/Done'
                              : 'Skip',
                          style: AppTextStyles.bodyLarge.copyWith(
                            color: AppColors.primary,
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
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    final active = index == _currentPage;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(left: 6),
      width: active ? 24 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: active ? AppColors.primary : AppColors.border,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  Widget _buildNotificationPage() {
    return _buildPageLayout(
      icon: Icons.notifications_active_outlined,
      title: 'Never Miss a Cleanup',
      subtitle:
          'Receive alerts when litter bins are overflowing, schedules are updated, or community events kick off on campus.',
      status: _notifStatus,
      onRequest: _requestNotificationPermission,
      permissionName: 'Notifications',
      instructions:
          'Enable notifications to stay informed on clean campus reminders.',
    );
  }

  Widget _buildForegroundLocationPage() {
    return _buildPageLayout(
      icon: Icons.location_on_outlined,
      title: 'Find Bins Near You',
      subtitle:
          'Allow PolyClean to pinpoint your live location so we can filter report zones and recommend disposal bins on campus.',
      status: _foregroundStatus,
      onRequest: _requestForegroundLocation,
      permissionName: 'Foreground Location',
      instructions: 'Enable precise location services while using the app.',
    );
  }

  Widget _buildBackgroundLocationPage() {
    return _buildPageLayout(
      icon: Icons.share_location_outlined,
      title: 'Seamless Campus Alerts (Optional)',
      subtitle:
          'Background location lets us remind you to keep the environment clean without keeping the app open. This is fully optional and safe.',
      status: _backgroundStatus,
      onRequest: _requestBackgroundLocation,
      permissionName: 'Background Location',
      instructions:
          'Set location access to "Allow all the time" in your device settings.',
    );
  }

  Widget _buildPageLayout({
    required IconData icon,
    required String title,
    required String subtitle,
    required PermissionStatus status,
    required VoidCallback onRequest,
    required String permissionName,
    required String instructions,
  }) {
    final isGranted = status.isGranted;
    final isPermanentlyDenied = status.isPermanentlyDenied;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Beautiful glowing icon card
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isGranted
                    ? AppColors.primary.withOpacity(0.12)
                    : AppColors.surface,
                border: Border.all(
                  color: isGranted ? AppColors.primary : AppColors.border,
                  width: 1.5,
                ),
                boxShadow: isGranted ? null : AppSpacing.shadowTight,
              ),
              child: Icon(
                isGranted ? Icons.check_circle_outline : icon,
                size: 36,
                color: isGranted ? AppColors.primary : AppColors.ink,
              ),
            ),
            const SizedBox(height: 20),

            // Title and descriptive subtitle
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.h3.copyWith(
                color: AppColors.ink,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppColors.body,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),

            // Centered Status Message
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isGranted ? Icons.verified : Icons.info_outline,
                  color: isGranted ? AppColors.primary : Colors.amber,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  isGranted
                      ? '$permissionName is active'
                      : 'Awaiting $permissionName',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: isGranted ? AppColors.primary : AppColors.ink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (!isGranted) ...[
              const SizedBox(height: 8),
              Text(
                instructions,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.muted,
                  height: 1.3,
                ),
              ),
            ],
            if (isPermanentlyDenied) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.danger.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.danger.withOpacity(0.4)),
                ),
                child: Text(
                  'Note: Permission has been permanently denied. Please click the button below to grant permission in your system settings.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.danger,
                    height: 1.3,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: isGranted
                    ? null
                    : (isPermanentlyDenied ? openAppSettings : onRequest),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isGranted
                      ? AppColors.surfaceAlt
                      : AppColors.primary,
                  disabledBackgroundColor: AppColors.surfaceAlt,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 28,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AppSpacing.buttonRadius,
                    ),
                  ),
                ),
                child: Text(
                  isGranted
                      ? 'Granted'
                      : (isPermanentlyDenied
                            ? 'Open Settings'
                            : 'Grant Permission'),
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: isGranted ? AppColors.muted : Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
