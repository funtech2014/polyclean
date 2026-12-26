import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../providers/auth_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/shared_widgets.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _storageService = StorageService();

  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;

  String? _selectedGender;
  String? _selectedDepartment;
  File? _imageFile;
  bool _isUploadingPhoto = false;
  bool _isSavingDetails = false;

  final List<String> _genders = ['Male', 'Female', 'Other'];

  final List<String> _departments = [
    'Computer Science',
    'Electrical Engineering',
    'Civil Engineering',
    'Statistics',
    'Science Laboratory Technology',
    'Office Technology Management',
    'Business Administration',
    'Accountancy',
    'Mass Communication',
  ];

  @override
  void initState() {
    super.initState();
    final user = Provider.of<AuthProvider>(context, listen: false).currentUser;
    if (user != null) {
      final nameParts = user.fullName.trim().split(RegExp(r'\s+'));
      final firstName = nameParts.isNotEmpty ? nameParts[0] : '';
      final lastName = nameParts.length > 1
          ? nameParts.sublist(1).join(' ')
          : '';

      _firstNameController = TextEditingController(text: firstName);
      _lastNameController = TextEditingController(text: lastName);
      _phoneController = TextEditingController(text: user.phone);
      _emailController = TextEditingController(text: user.email);
      _selectedGender = user.gender;
      // Normalise department or pick first if mismatch
      if (user.department != null && _departments.contains(user.department)) {
        _selectedDepartment = user.department;
      } else if (user.department != null && user.department!.isNotEmpty) {
        _selectedDepartment = user.department;
        if (!_departments.contains(user.department)) {
          _departments.add(user.department!);
        }
      }
    } else {
      _firstNameController = TextEditingController();
      _lastNameController = TextEditingController();
      _phoneController = TextEditingController();
      _emailController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    final user = Provider.of<AuthProvider>(context, listen: false).currentUser;
    if (user == null) return;

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 50,
        maxWidth: 600,
      );

      if (picked != null) {
        setState(() {
          _imageFile = File(picked.path);
          _isUploadingPhoto = true;
        });

        if (mounted) {
          AppSnackbar.showSuccess(context, 'Uploading profile photo...');
        }

        final storagePath = 'profiles/${user.uid}.jpg';
        final downloadUrl = await _storageService.uploadImage(
          _imageFile!,
          storagePath,
        );

        if (mounted) {
          final authProvider = Provider.of<AuthProvider>(
            context,
            listen: false,
          );
          await authProvider.updateProfilePhoto(downloadUrl);
          AppSnackbar.showSuccess(
            context,
            'Profile picture updated successfully!',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Failed to update photo: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });
      }
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                child: Text(
                  'SELECT PROFILE IMAGE',
                  style: AppTextStyles.eyebrow,
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
                title: Text('Take Photo', style: AppTextStyles.bodyMedium),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndUploadImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
                title: Text(
                  'Choose from Gallery',
                  style: AppTextStyles.bodyMedium,
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndUploadImage(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _saveProfileDetails() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final first = _firstNameController.text.trim();
    final last = _lastNameController.text.trim();
    final combinedFullName = '$first $last'.trim();
    final phone = _phoneController.text.trim();

    if (phone.length != 11) {
      AppSnackbar.showError(context, 'Phone number must be exactly 11 digits');
      return;
    }

    setState(() {
      _isSavingDetails = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      await authProvider.updateProfileDetails(
        fullName: combinedFullName,
        phone: phone,
        gender: _selectedGender,
        department: _selectedDepartment,
      );

      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Profile details updated successfully!',
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Failed to save changes: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSavingDetails = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<AuthProvider>(context, listen: false).currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Edit Profile', style: AppTextStyles.h3),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. Centered Circle Avatar with camera overlay (isolated via Consumer)
                Consumer<AuthProvider>(
                  builder: (context, authProv, _) {
                    final u = authProv.currentUser;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: AppSpacing.shadowTight,
                          ),
                          child: AppAvatar(
                            photoUrl: u?.photoUrl,
                            fullName: u?.fullName ?? '',
                            radius: 46,
                          ),
                        ),
                        if (_isUploadingPhoto)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.4),
                                shape: BoxShape.circle,
                              ),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _showImageSourceSheet,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 16),

                // 2. Your Information Title
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'YOUR INFORMATION',
                    style: AppTextStyles.eyebrow.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // 3. First Name
                AppTextField(
                  label: 'First Name',
                  hintText: 'Enter your first name',
                  controller: _firstNameController,
                  prefixIcon: Icons.person_outline_rounded,
                ),
                const SizedBox(height: 8),

                // 4. Last Name
                AppTextField(
                  label: 'Last Name',
                  hintText: 'Enter your last name',
                  controller: _lastNameController,
                  prefixIcon: Icons.person_outline_rounded,
                ),
                const SizedBox(height: 8),

                // 5. Phone
                AppTextField(
                  label: 'Phone Number',
                  hintText: 'Enter 11-digit phone number',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  prefixIcon: Icons.phone_outlined,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                ),
                const SizedBox(height: 8),

                // 6. Email ID (Read-only)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EMAIL ADDRESS',
                      style: AppTextStyles.eyebrow.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _emailController,
                      readOnly: true,
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: AppColors.muted,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 12,
                        ),
                        prefixIcon: const Icon(
                          Icons.email_outlined,
                          color: AppColors.muted,
                          size: 20,
                        ),
                        filled: true,
                        fillColor: AppColors.background,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.buttonRadius,
                          ),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.buttonRadius,
                          ),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 7. Gender Dropdown
                AppDropdown<String>(
                  label: 'Gender',
                  value: _selectedGender,
                  hintText: 'Select Gender',
                  items: _genders
                      .map(
                        (g) => AppDropdownItem<String>(
                          value: g,
                          icon: Icons.wc_rounded,
                          label: g,
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedGender = val;
                    });
                  },
                  validator: (val) => (val == null || val.isEmpty)
                      ? 'Please select Gender'
                      : null,
                ),
                const SizedBox(height: 8),

                // 8. Department Dropdown
                AppDropdown<String>(
                  label: 'Department',
                  value: _selectedDepartment,
                  hintText: 'Select Department',
                  items: _departments
                      .map(
                        (d) => AppDropdownItem<String>(
                          value: d,
                          icon: Icons.school_outlined,
                          label: d,
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedDepartment = val;
                    });
                  },
                  validator: (val) => (val == null || val.isEmpty)
                      ? 'Please select Department'
                      : null,
                ),

                const SizedBox(height: 24),

                // Premium Save Changes Solid Button at the bottom
                PrimaryButton(
                  text: 'Save Changes',
                  isLoading: _isSavingDetails,
                  onPressed: _saveProfileDetails,
                  icon: Icons.done_all_rounded,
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
