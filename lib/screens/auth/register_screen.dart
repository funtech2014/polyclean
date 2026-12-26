import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_spacing.dart';
import '../../widgets/shared_widgets.dart';
import '../../views/onboarding/permission_onboarding_screen.dart';
import '../user/user_shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _matricIdController = TextEditingController();
  final _departmentController = TextEditingController();

  bool _isPasswordObscure = true;

  String? _fullNameError;
  String? _emailError;
  String? _passwordError;
  String? _phoneError;
  String? _matricIdError;
  String? _departmentError;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _matricIdController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  void _validateAndSubmit() async {
    setState(() {
      _fullNameError = null;
      _emailError = null;
      _passwordError = null;
      _phoneError = null;
      _matricIdError = null;
      _departmentError = null;
    });

    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final phone = _phoneController.text.trim();
    final matricId = _matricIdController.text.trim();
    final dept = _departmentController.text.trim();

    bool hasError = false;

    if (fullName.isEmpty) {
      _fullNameError = 'Full name is required';
      hasError = true;
    } else if (!RegExp(r"^[a-zA-Z\s'-]+$").hasMatch(fullName)) {
      _fullNameError =
          'Name can only contain letters, spaces, hyphens, and apostrophes';
      hasError = true;
    } else if (fullName.length < 3) {
      _fullNameError = 'Name must be at least 3 characters long';
      hasError = true;
    }

    if (email.isEmpty) {
      _emailError = 'Email address is required';
      hasError = true;
    } else if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      _emailError = 'Please enter a valid email address';
      hasError = true;
    }

    if (phone.isEmpty) {
      _phoneError = 'Phone number is required';
      hasError = true;
    } else if (!RegExp(r'^\+?[0-9\s\-()]+$').hasMatch(phone)) {
      _phoneError =
          'Phone number can only contain numbers and symbols (+, -, ())';
      hasError = true;
    } else {
      final digitsOnly = phone.replaceAll(RegExp(r'\D'), '');
      if (digitsOnly.length != 11) {
        _phoneError = 'Phone number must have exactly 11 digits';
        hasError = true;
      }
    }

    if (matricId.isEmpty) {
      _matricIdError = 'Matric or Staff ID is required';
      hasError = true;
    } else if (matricId.length < 5) {
      _matricIdError = 'ID must be at least 5 characters long';
      hasError = true;
    } else if (!RegExp(r'^[a-zA-Z0-9/\s\-]+$').hasMatch(matricId)) {
      _matricIdError =
          'ID can only contain letters, numbers, slashes (/), and dashes (-)';
      hasError = true;
    }

    if (dept.isNotEmpty) {
      if (!RegExp(r"^[a-zA-Z\s'-]+$").hasMatch(dept)) {
        _departmentError = 'Department can only contain letters and spaces';
        hasError = true;
      } else if (dept.length < 3) {
        _departmentError = 'Department must be at least 3 characters long';
        hasError = true;
      }
    }

    if (password.isEmpty) {
      _passwordError = 'Password is required';
      hasError = true;
    } else if (password.trim().isEmpty) {
      _passwordError = 'Password cannot be only spaces';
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

    await authProvider.signUp(
      fullName: fullName,
      email: email,
      password: password,
      phone: phone,
      matricOrStaffId: matricId,
      department: dept.isNotEmpty ? dept : null,
    );

    if (!mounted) return;

    if (authProvider.errorMessage != null) {
      AppSnackbar.showError(context, authProvider.errorMessage!);
    } else if (authProvider.isLoggedIn) {
      AppSnackbar.showSuccess(context, 'Account created successfully!');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => PermissionOnboardingScreen(
            onOnboardingComplete: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (context) => const UserShell()),
              );
            },
          ),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Create Account', style: AppTextStyles.h3),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          Positioned(
            top: -120,
            left: -100,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withOpacity(0.06),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontalPadding,
                vertical: 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Join PolyClean', style: AppTextStyles.h2),
                  const SizedBox(height: 4),
                  Text(
                    'Sign up to make Federal Polytechnic Ede campus green, clean, and healthy for everyone.',
                    style: AppTextStyles.bodyLarge,
                  ),
                  const SizedBox(height: 24),

                  // Form fields
                  AppTextField(
                    label: 'Full Name',
                    hintText: 'e.g., Tunde Adeleke',
                    controller: _fullNameController,
                    prefixIcon: Icons.person_outline,
                    errorText: _fullNameError,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Email Address',
                    hintText: 'e.g., tunde@fedpoede.edu.ng',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: Icons.email_outlined,
                    errorText: _emailError,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Phone Number',
                    hintText: 'e.g., 08102514058',
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9+\-()\s]'),
                      ),
                      LengthLimitingTextInputFormatter(11),
                    ],
                    prefixIcon: Icons.phone_outlined,
                    errorText: _phoneError,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Matriculation or Staff ID',
                    hintText: 'e.g., FPE/FT/2026/0001',
                    controller: _matricIdController,
                    inputFormatters: [_UpperCaseTextFormatter()],
                    prefixIcon: Icons.badge_outlined,
                    errorText: _matricIdError,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Department (Optional)',
                    hintText: 'e.g., Computer Science',
                    controller: _departmentController,
                    prefixIcon: Icons.business_outlined,
                    errorText: _departmentError,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Password',
                    hintText: 'Create a strong password (min 6 chars)',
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
                  const SizedBox(height: 24),

                  // Submit Button
                  PrimaryButton(
                    text: 'Sign Up',
                    onPressed: _validateAndSubmit,
                    isLoading: authProvider.isLoading,
                    icon: Icons.person_add_outlined,
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
