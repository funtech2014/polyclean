import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/admin_bootstrap_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_spacing.dart';
import '../../views/onboarding/permission_onboarding_screen.dart';
import 'login_screen.dart';
import '../user/user_shell.dart';
import '../admin/admin_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _scaleAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _animationController.forward();
    _bootstrapAndRoute();
  }

  Future<void> _bootstrapAndRoute() async {
    try {
      // 1. Run Admin Bootstrap sequence in the background
      final bootstrapService = AdminBootstrapService(AuthService());
      await bootstrapService.bootstrap();
    } catch (e) {
      print('Splash: Bootstrap warning ignored: $e');
    }

    // Give the gorgeous animation at least 1.8 seconds of screen time
    await Future.delayed(const Duration(milliseconds: 1800));

    if (!mounted) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Wait until AuthProvider has completed its initial auth state loading
    while (!authProvider.isInitialized) {
      await Future.delayed(const Duration(milliseconds: 100));
    }

    if (!mounted) return;

    if (authProvider.isLoggedIn) {
      if (authProvider.isAdmin) {
        _navigate(const AdminShell());
      } else {
        final prefs = await SharedPreferences.getInstance();
        final onboardingCompleted =
            prefs.getBool('onboarding_completed') ?? false;

        if (onboardingCompleted) {
          _navigate(const UserShell());
        } else {
          final permissions =
              await PermissionOnboardingScreen.resolvePendingPermissions();
          if (permissions.pages.isEmpty) {
            await prefs.setBool('onboarding_completed', true);
            _navigate(const UserShell());
          } else {
            _navigate(
              PermissionOnboardingScreen(
                onOnboardingComplete: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (context) => const UserShell()),
                  );
                },
              ),
            );
          }
        }
      }
    } else {
      _navigate(const LoginScreen());
    }
  }

  void _navigate(Widget screen) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 250),
      ),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Ambient brand glow, consistent with the onboarding screen's treatment
          Positioned(
            top: -120,
            right: -80,
            child: _glow(AppColors.primary.withOpacity(0.10), 320),
          ),
          Positioned(
            bottom: -100,
            left: -100,
            child: _glow(AppColors.primaryLight.withOpacity(0.08), 280),
          ),
          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Hero(
                      tag: 'app_logo',
                      child: Container(
                        width: 128,
                        height: 128,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: AppSpacing.shadowFloating,
                        ),
                        child: SvgPicture.asset(
                          'assets/logo/polyclean_icon.svg',
                          width: 80,
                          height: 80,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'PolyClean',
                      style: AppTextStyles.h1.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'FEDERAL POLYTECHNIC EDE',
                      style: AppTextStyles.eyebrow.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 56),
                    const _SplashProgressBar(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glow(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

/// Slim indeterminate pill-shaped progress indicator used in place of the
/// previous circular spinner, matching the flatter "modern SaaS" language.
class _SplashProgressBar extends StatelessWidget {
  const _SplashProgressBar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 84,
      height: 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: const LinearProgressIndicator(
          backgroundColor: AppColors.border,
          valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
        ),
      ),
    );
  }
}
