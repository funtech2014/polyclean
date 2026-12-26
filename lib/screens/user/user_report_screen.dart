import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../providers/bin_provider.dart';
import '../../models/report_model.dart';
import '../../models/bin_model.dart';
import '../../services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';
import 'user_shell.dart';

class UserReportScreen extends StatefulWidget {
  const UserReportScreen({super.key});

  @override
  State<UserReportScreen> createState() => _UserReportScreenState();
}

class _UserReportScreenState extends State<UserReportScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationNameController = TextEditingController();

  String _priority = 'medium'; // 'low', 'medium', 'high'
  File? _imageFile;
  double? _latitude;
  double? _longitude;
  String? _selectedBinId;

  String? _titleError;
  String? _descriptionError;
  String? _locationError;

  bool _isLocating = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationNameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 60,
        maxWidth: 1280,
      );
      if (picked != null) {
        setState(() {
          _imageFile = File(picked.path);
        });
      }
    } catch (e) {
      AppSnackbar.showError(context, 'Failed to pick image: $e');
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
                padding: const EdgeInsets.all(16.0),
                child: Text('SELECT IMAGE', style: AppTextStyles.eyebrow),
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: AppColors.primary,
                ),
                title: Text('Take Photo', style: AppTextStyles.bodyLarge),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                ),
                title: Text(
                  'Choose from Gallery',
                  style: AppTextStyles.bodyLarge,
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _fetchCurrentLocation() async {
    setState(() {
      _isLocating = true;
    });

    try {
      final position = await LocationService().refreshLocation(force: true);
      if (position == null) {
        throw 'Unable to acquire location details. Please ensure GPS is enabled.';
      }
      final friendlyName = await LocationService().getReadableLocationName(
        position.latitude,
        position.longitude,
      );
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _locationNameController.text = friendlyName;
      });
      if (mounted) {
        AppSnackbar.showSuccess(context, 'Location retrieved successfully!');
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Failed to retrieve location: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLocating = false;
        });
      }
    }
  }

  void _submitReport() async {
    setState(() {
      _titleError = null;
      _descriptionError = null;
      _locationError = null;
    });

    final title = _titleController.text.trim();
    final desc = _descriptionController.text.trim();
    final locationName = _locationNameController.text.trim();

    bool hasError = false;

    if (title.isEmpty) {
      _titleError = 'Title is required';
      hasError = true;
    }
    if (desc.isEmpty) {
      _descriptionError = 'Description is required';
      hasError = true;
    }
    if (locationName.isEmpty) {
      _locationError = 'Location name or coordinates are required';
      hasError = true;
    }

    if (hasError) {
      setState(() {});
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final reportProvider = Provider.of<ReportProvider>(context, listen: false);

    final user = authProvider.currentUser;
    if (user == null) return;

    final reportId = const Uuid().v4();

    final report = ReportModel(
      reportId: reportId,
      userId: user.uid,
      reporterName: user.fullName,
      reporterPhone: user.phone,
      reporterPhotoUrl: user.photoUrl,
      title: title,
      description: desc,
      latitude: _latitude,
      longitude: _longitude,
      locationName: locationName,
      binId: _selectedBinId,
      status: 'pending',
      priority: _priority,
      createdAt: DateTime.now(),
    );

    try {
      await reportProvider.createReport(report, _imageFile);
      if (!mounted) return;
      _showSuccessDialog();
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Submission failed: $e');
      }
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.primarySurface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: AppColors.success,
                  size: 48,
                ),
              ),
              const SizedBox(height: 24),
              Text('REPORT LOGGED!', style: AppTextStyles.h3),
              const SizedBox(height: 8),
              Text(
                'Your waste report has been successfully uploaded. Administrators and cleaning crews have been alerted.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  text: 'Back to Home',
                  onPressed: () {
                    Navigator.pop(context); // Close dialog
                    _clearForm();
                    context.findAncestorStateOfType<UserShellState>()?.setTab(
                      0,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _clearForm() {
    _titleController.clear();
    _descriptionController.clear();
    _locationNameController.clear();
    setState(() {
      _priority = 'medium';
      _imageFile = null;
      _latitude = null;
      _longitude = null;
      _selectedBinId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final reportProvider = Provider.of<ReportProvider>(context);
    final binProvider = Provider.of<BinProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Report Waste', style: AppTextStyles.h3)),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _fetchCurrentLocation,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenHorizontalPadding,
              vertical: 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Report Campus Waste', style: AppTextStyles.h2),
                const SizedBox(height: 2),
                Text(
                  'Help keep Federal Polytechnic Ede sparkling clean by reporting litter, garbage piles, or overflowing bins.',
                  style: AppTextStyles.bodyLarge,
                ),
                const SizedBox(height: 12),

                // Title Field
                AppTextField(
                  label: 'Report Title',
                  hintText: 'e.g., Plastic bottle pile behind library',
                  controller: _titleController,
                  prefixIcon: Icons.title_rounded,
                  errorText: _titleError,
                ),
                const SizedBox(height: 10),

                // Description Field
                AppTextField(
                  label: 'Description & Details',
                  hintText:
                      'Provide some context about the trash type or exact spots...',
                  controller: _descriptionController,
                  maxLines: 3,
                  prefixIcon: Icons.description_outlined,
                  errorText: _descriptionError,
                ),
                const SizedBox(height: 10),

                // Priority Selector
                Text('PRIORITY LEVEL', style: AppTextStyles.eyebrow),
                const SizedBox(height: 4),
                Row(
                  children: ['low', 'medium', 'high'].map((p) {
                    final isSel = _priority == p;
                    final chipColor = p == 'high'
                        ? AppColors.danger
                        : (p == 'medium' ? AppColors.warning : AppColors.muted);

                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Center(
                            child: Text(
                              p.toUpperCase(),
                              style: TextStyle(
                                fontSize: AppColors.sizeBodyMedium,
                                fontWeight: FontWeight.bold,
                                color: isSel ? Colors.white : AppColors.body,
                              ),
                            ),
                          ),
                          selected: isSel,
                          selectedColor: chipColor,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.buttonRadius,
                            ),
                            side: BorderSide(
                              color: isSel
                                  ? Colors.transparent
                                  : AppColors.border,
                              width: 1,
                            ),
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _priority = p;
                              });
                            }
                          },
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),

                // Location Name with Use My Location Button
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'LOCATION / BUILDING',
                          style: AppTextStyles.eyebrow,
                        ),
                        GestureDetector(
                          onTap: _isLocating ? null : _fetchCurrentLocation,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _isLocating
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.5,
                                        valueColor: AlwaysStoppedAnimation(
                                          AppColors.primary,
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.my_location,
                                      size: 14,
                                      color: AppColors.primary,
                                    ),
                              const SizedBox(width: 4),
                              Text(
                                'Use my location',
                                style: AppTextStyles.bodyMediumPrimary.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _locationNameController,
                      style: AppTextStyles.bodyLarge,
                      decoration: InputDecoration(
                        hintText: 'e.g., Admin Block Block A staircase',
                        prefixIcon: const Icon(
                          Icons.location_on_outlined,
                          color: AppColors.muted,
                        ),
                        errorText: _locationError,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Optional Bin Picker Streamed
                StreamBuilder<List<BinModel>>(
                  stream: binProvider.streamActiveBins(),
                  builder: (context, snapshot) {
                    final bins = snapshot.data ?? [];
                    // Only bins that actually exist in the database are offered —
                    // reports.binId is a foreign key, so any placeholder id here
                    // would be rejected on submit.
                    return AppDropdown<String?>(
                      label: 'Associated waste bin (optional)',
                      hintText: bins.isEmpty
                          ? 'No registered bins yet'
                          : 'Select near bin (if relevant)',
                      value: _selectedBinId,
                      items: [
                        const AppDropdownItem<String?>(
                          value: null,
                          label: 'None / General litter',
                        ),
                        ...bins.map(
                          (bin) => AppDropdownItem<String?>(
                            value: bin.binId,
                            label: '${bin.name} (${bin.zone})',
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _selectedBinId = val;
                        });
                      },
                    );
                  },
                ),
                const SizedBox(height: 10),

                // Image Picker Preview Area
                Text('UPLOAD EVIDENCE PHOTO', style: AppTextStyles.eyebrow),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: _showImageSourceSheet,
                  child: Container(
                    width: double.infinity,
                    height: 140,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.cardRadius,
                      ),
                      border: Border.all(
                        color: AppColors.border,
                        style: _imageFile == null
                            ? BorderStyle.solid
                            : BorderStyle.none,
                      ),
                    ),
                    child: _imageFile == null
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.add_a_photo_outlined,
                                color: AppColors.muted,
                                size: 32,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Snap or Upload Evidence Photo',
                                style: AppTextStyles.bodyMediumMuted,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'JPEG / PNG formatted, up to 1280px',
                                style: AppTextStyles.eyebrow,
                              ),
                            ],
                          )
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.cardRadius,
                                ),
                                child: Image.file(
                                  _imageFile!,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _imageFile = null;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 14),

                // Submit Button with loader
                PrimaryButton(
                  text: 'Submit Report',
                  onPressed: _submitReport,
                  isLoading: reportProvider.isLoading,
                  icon: Icons.send_rounded,
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
