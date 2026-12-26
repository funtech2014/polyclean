import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_spacing.dart';
import '../../widgets/shared_widgets.dart';
import '../../views/onboarding/permission_onboarding_screen.dart';
import 'register_screen.dart';
import '../user/user_shell.dart';
import '../admin/admin_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isPasswordObscure = true;
  bool _isNavigating = false;
  bool _isSendingResetLink = false;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _validateAndSubmit() async {
    setState(() {
      _emailError = null;
      _passwordError = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    bool hasError = false;

    if (email.isEmpty) {
      _emailError = 'Email address is required';
      hasError = true;
    } else if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      _emailError = 'Please enter a valid email';
      hasError = true;
    }

    if (password.isEmpty) {
      _passwordError = 'Password is required';
      hasError = true;
    } else if (password.length < 6) {
      _passwordError = 'Password must be at least 6 characters';
      hasError = true;
    }

    if (hasError) {
      setState(() {});
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    await authProvider.signIn(email, password);

    if (!mounted) return;

    if (authProvider.errorMessage != null) {
      AppSnackbar.showError(context, authProvider.errorMessage!);
    } else if (authProvider.isLoggedIn) {
      AppSnackbar.showSuccess(context, 'Signed in successfully!');

      // Let's check onboarding status before proceeding to shell
      final user = authProvider.currentUser;
      if (user != null && user.role == 'admin') {
        _navigate(const AdminShell());
      } else {
        final prefs = await SharedPreferences.getInstance();
        final onboardingCompleted =
            prefs.getBool('onboarding_completed') ?? false;

        if (!mounted) return;

        if (onboardingCompleted) {
          _navigate(const UserShell());
        } else {
          // Resolve permission status while still on the login page (its own
          // button spinner keeps showing) so we never flash a separate
          // loading screen before landing on onboarding or the home shell.
          setState(() => _isNavigating = true);
          final permissions =
              await PermissionOnboardingScreen.resolvePendingPermissions();
          if (!mounted) return;

          if (permissions.pages.isEmpty) {
            await prefs.setBool('onboarding_completed', true);
            _navigate(const UserShell());
          } else {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => PermissionOnboardingScreen(
                  initialPermissions: permissions,
                  onOnboardingComplete: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (context) => const UserShell(),
                      ),
                    );
                  },
                ),
              ),
            );
          }
        }
      }
    }
  }

  /// Uses whatever is currently in the email field to send a password reset
  /// link — there's no separate "forgot password" page. Shows an inline
  /// error on the same email field when it's empty or invalid instead of
  /// sending anything.
  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();

    setState(() {
      _emailError = null;
    });

    if (email.isEmpty) {
      setState(() {
        _emailError =
            'Enter your email above, then tap "Forgot password?" again';
      });
      return;
    }

    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      setState(() {
        _emailError = 'Please enter a valid email';
      });
      return;
    }

    setState(() => _isSendingResetLink = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    await authProvider.resetPassword(email);

    if (!mounted) return;
    setState(() => _isSendingResetLink = false);

    if (authProvider.errorMessage != null) {
      AppSnackbar.showError(context, authProvider.errorMessage!);
    } else {
      AppSnackbar.showSuccess(context, 'Password reset link sent to $email');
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
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            top: -140,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withOpacity(0.08),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontalPadding,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 24),
                          // Brand Header Block
                          Center(
                            child: Column(
                              children: [
                                Hero(
                                  tag: 'app_logo',
                                  child: Container(
                                    width: 72,
                                    height: 72,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: AppSpacing.shadowTight,
                                    ),
                                    child: SvgPicture.asset(
                                      'assets/logo/polyclean_icon.svg',
                                      width: 44,
                                      height: 44,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'PolyClean',
                                  style: AppTextStyles.h2.copyWith(
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Ede Smart Waste Management App',
                                  style: AppTextStyles.bodyMediumMuted,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 32),
                          Text('Welcome back', style: AppTextStyles.h1),
                          const SizedBox(height: 4),
                          Text(
                            'Sign in to report waste and keep Federal Polytechnic Ede clean.',
                            style: AppTextStyles.bodyLarge,
                          ),
                          const SizedBox(height: 24),

                          // Form card
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.lg20),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.cardRadius,
                              ),
                              border: Border.all(color: AppColors.border),
                              boxShadow: AppSpacing.shadowCard,
                            ),
                            child: Column(
                              children: [
                                AppTextField(
                                  label: 'Email Address',
                                  hintText: 'e.g., student@fedpoede.edu.ng',
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  prefixIcon: Icons.email_outlined,
                                  errorText: _emailError,
                                ),
                                const SizedBox(height: 14),
                                AppTextField(
                                  label: 'Password',
                                  hintText: 'Enter your account password',
                                  controller: _passwordController,
                                  isObscure: _isPasswordObscure,
                                  prefixIcon: Icons.lock_outlined,
                                  suffixIcon: _isPasswordObscure
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  onSuffixTap: () {
                                    setState(() {
                                      _isPasswordObscure = !_isPasswordObscure;
                                    });
                                  },
                                  errorText: _passwordError,
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _isSendingResetLink
                                        ? null
                                        : _handleForgotPassword,
                                    child: Text(
                                      _isSendingResetLink
                                          ? 'Sending reset link...'
                                          : 'Forgot password?',
                                      style: AppTextStyles.bodyMediumPrimary
                                          .copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                PrimaryButton(
                                  text: 'Sign In',
                                  onPressed: _validateAndSubmit,
                                  isLoading:
                                      authProvider.isLoading || _isNavigating,
                                  icon: Icons.login,
                                ),
                              ],
                            ),
                          ),

                          const Spacer(),
                          // Navigation to Register Screen
                          Center(
                            child: TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  PageRouteBuilder(
                                    pageBuilder:
                                        (
                                          context,
                                          animation,
                                          secondaryAnimation,
                                        ) => const RegisterScreen(),
                                    transitionsBuilder:
                                        (
                                          context,
                                          animation,
                                          secondaryAnimation,
                                          child,
                                        ) {
                                          final slide =
                                              Tween<Offset>(
                                                begin: const Offset(1, 0),
                                                end: Offset.zero,
                                              ).animate(
                                                CurvedAnimation(
                                                  parent: animation,
                                                  curve: Curves.easeInOutCubic,
                                                ),
                                              );
                                          return SlideTransition(
                                            position: slide,
                                            child: child,
                                          );
                                        },
                                    transitionDuration: const Duration(
                                      milliseconds: 350,
                                    ),
                                  ),
                                );
                              },
                              child: RichText(
                                text: TextSpan(
                                  text: "Don't have an account? ",
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.body,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: 'Sign Up',
                                      style: AppTextStyles.bodyMediumPrimary
                                          .copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
