import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/notification_provider.dart';
import '../../models/notification_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';

class AdminBroadcastScreen extends StatefulWidget {
  final VoidCallback? onMenuPressed;
  const AdminBroadcastScreen({super.key, this.onMenuPressed});

  @override
  State<AdminBroadcastScreen> createState() => _AdminBroadcastScreenState();
}

class _AdminBroadcastScreenState extends State<AdminBroadcastScreen> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String _announcementType = 'general'; // 'general', 'collection', 'warning'

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _dispatchBroadcast() async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();

    if (title.isEmpty || body.isEmpty) {
      AppSnackbar.showError(
        context,
        'Please complete both title and description body fields.',
      );
      return;
    }

    final notifProvider = Provider.of<NotificationProvider>(
      context,
      listen: false,
    );

    final notif = NotificationModel(
      notificationId: const Uuid().v4(),
      title: title,
      body: body,
      type: 'broadcast',
      isRead: false,
      createdAt: DateTime.now(),
    );

    try {
      await notifProvider.broadcast(notif);
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Announcement successfully broadcast to all campus users!',
        );
        _clearForm();
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Broadcast failed: $e');
      }
    }
  }

  void _clearForm() {
    _titleController.clear();
    _bodyController.clear();
    setState(() {
      _announcementType = 'general';
    });
  }

  @override
  Widget build(BuildContext context) {
    final notifProvider = Provider.of<NotificationProvider>(context);

    // Dynamic icon colors for live preview based on selection
    IconData previewIcon = Icons.campaign_outlined;
    Color previewColor = AppColors.accentPurple;
    Color previewBg = AppColors.accentPurpleSurface;

    if (_announcementType == 'warning') {
      previewIcon = Icons.warning_amber_rounded;
      previewColor = AppColors.danger;
      previewBg = AppColors.getStatusSurfaceColor('rejected');
    } else if (_announcementType == 'collection') {
      previewIcon = Icons.local_shipping_outlined;
      previewColor = AppColors.primary;
      previewBg = AppColors.primarySurface;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: widget.onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu),
                onPressed: widget.onMenuPressed,
              )
            : null,
        title: Text('System Broadcast', style: AppTextStyles.h3),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontalPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Compose Announcement', style: AppTextStyles.h2),
              const SizedBox(height: 4),
              Text(
                'Broadcast emergency warnings, schedule delays, or ecological guidelines directly to every student and staff device.',
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: 24),

              // Title input
              AppTextField(
                label: 'Announcement Title',
                hintText: 'e.g., Main campus evacuation schedule changes',
                controller: _titleController,
                prefixIcon: Icons.title,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),

              // Body description input
              AppTextField(
                label: 'Announcement Description Body',
                hintText: 'Write details regarding this broadcast alert...',
                controller: _bodyController,
                maxLines: 4,
                prefixIcon: Icons.notes,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),

              // Live preview of the selected announcement type
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: previewBg,
                  borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                  border: Border.all(color: previewColor.withOpacity(0.25)),
                ),
                child: Row(
                  children: [
                    Icon(previewIcon, color: previewColor, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _titleController.text.trim().isEmpty
                            ? 'Notification preview'
                            : _titleController.text.trim(),
                        style: AppTextStyles.bodyLarge.copyWith(
                          color: previewColor,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Type Selector Chips
              Text('ANNOUNCEMENT CLASSIFICATION', style: AppTextStyles.eyebrow),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildTypeChip(
                    'general',
                    'General Purple',
                    AppColors.accentPurple,
                  ),
                  const SizedBox(width: 8),
                  _buildTypeChip(
                    'collection',
                    'Collection Blue',
                    AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  _buildTypeChip('warning', 'Warning Red', AppColors.danger),
                ],
              ),

              const SizedBox(height: 36),

              // Broadcast Button
              PrimaryButton(
                text: 'Broadcast to All Devices',
                isLoading: notifProvider.isLoading,
                onPressed: _dispatchBroadcast,
                icon: Icons.campaign_rounded,
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeChip(String type, String label, Color color) {
    final isSel = _announcementType == type;
    return ChoiceChip(
      label: Text(
        type.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: isSel ? Colors.white : color,
        ),
      ),
      selected: isSel,
      selectedColor: color,
      backgroundColor: AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
        side: BorderSide(color: color.withOpacity(0.3)),
      ),
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _announcementType = type;
          });
        }
      },
    );
  }
}
