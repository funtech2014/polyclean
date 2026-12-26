import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/report_provider.dart';
import '../../models/report_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';

class UserReportDetailScreen extends StatelessWidget {
  final String reportId;

  const UserReportDetailScreen({super.key, required this.reportId});

  void _confirmDeleteReport(
    BuildContext context,
    ReportProvider reportProvider,
  ) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return const ConfirmDialog(
          title: 'DELETE REPORT',
          content:
              'Are you sure you want to permanently delete this report? This will remove all associated images from Cloud Storage and database history.',
          confirmText: 'Delete',
          cancelText: 'Cancel',
          isDestructive: true,
        );
      },
    );

    if (confirm == true) {
      try {
        await reportProvider.deleteReport(reportId);
        if (context.mounted) {
          AppSnackbar.showSuccess(context, 'Report deleted successfully.');
          Navigator.of(context).pop(); // Go back
        }
      } catch (e) {
        if (context.mounted) {
          AppSnackbar.showError(context, 'Failed to delete report: $e');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportProvider = Provider.of<ReportProvider>(context, listen: false);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Report Details', style: AppTextStyles.h3),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: StreamBuilder<ReportModel>(
          stream: reportProvider.streamSingleReport(reportId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError || !snapshot.hasData) {
              return EmptyState(
                icon: Icons.error_outline_rounded,
                headline: 'Error loading details',
                description:
                    'We were unable to find or load the requested waste report details.',
                actionText: 'Back',
                onActionTap: () => Navigator.pop(context),
              );
            }

            final report = snapshot.data!;
            final formattedDate = DateFormat(
              'MMMM dd, yyyy · hh:mm a',
            ).format(report.createdAt);

            final updatedDate = report.updatedAt != null
                ? DateFormat(
                    'MMMM dd, yyyy · hh:mm a',
                  ).format(report.updatedAt!)
                : null;

            final resolvedDate = report.resolvedAt != null
                ? DateFormat(
                    'MMMM dd, yyyy · hh:mm a',
                  ).format(report.resolvedAt!)
                : null;

            final isPending = report.status.toLowerCase() == 'pending';

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screenHorizontalPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Signature Visual Banner Photo (If exists)
                  if (report.imageUrl != null &&
                      report.imageUrl!.trim().isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      height: 220,
                      decoration: BoxDecoration(
                        boxShadow: AppSpacing.shadowCard,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.cardRadius,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.cardRadius,
                        ),
                        child: Image.network(
                          report.imageUrl!,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          },
                          errorBuilder: (_, __, ___) => Container(
                            color: AppColors.border,
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.broken_image_outlined,
                                  size: 48,
                                  color: AppColors.muted,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Failed to load report image',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // 2. Title and Status Chip Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(report.title, style: AppTextStyles.h2),
                      ),
                      const SizedBox(width: 8),
                      StatusChip(status: report.status),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 3. Location, Priority, and Date Indicators
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySurface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.priority_high_outlined,
                              color: AppColors.primary,
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${report.priority.toUpperCase()} PRIORITY',
                              style: AppTextStyles.eyebrow.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          formattedDate,
                          style: AppTextStyles.bodyMediumMuted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),
                  const Divider(color: AppColors.border, height: 1),
                  const SizedBox(height: 18),

                  // 4. Description Section
                  Text('DESCRIPTION & DETAILS', style: AppTextStyles.eyebrow),
                  const SizedBox(height: 6),
                  Text(
                    report.description,
                    style: AppTextStyles.bodyLarge.copyWith(
                      height: 1.6,
                      color: AppColors.ink,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 5. Geographic Info
                  Text('CAMPUS PLACEMENT', style: AppTextStyles.eyebrow),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: AppColors.danger,
                          size: 28,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                report.locationName,
                                style: AppTextStyles.bodyLarge.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (report.latitude != null &&
                                  report.longitude != null)
                                Text(
                                  'Coordinates: (${report.latitude!.toStringAsFixed(5)}, ${report.longitude!.toStringAsFixed(5)})',
                                  style: AppTextStyles.bodyMediumMuted,
                                )
                              else
                                Text(
                                  'General campus area',
                                  style: AppTextStyles.bodyMediumMuted,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 6. Timeline and Assignments Card
                  Text(
                    'CLEANING ASSIGNMENT STATUS',
                    style: AppTextStyles.eyebrow,
                  ),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DetailRow(
                          icon: report.assignedTo != null
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          label: 'Assigned Cleaning Crew',
                          value: report.assignedTo ?? 'Pending Assignment',
                          isDone: report.assignedTo != null,
                        ),
                        const Divider(color: AppColors.border, height: 24),
                        DetailRow(
                          icon: report.adminNote != null
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          label: 'Admin Action Note',
                          value:
                              report.adminNote ??
                              'No comments or actions documented yet.',
                          isDone: report.adminNote != null,
                        ),
                        if (updatedDate != null) ...[
                          const Divider(color: AppColors.border, height: 24),
                          DetailRow(
                            icon: Icons.check_circle,
                            label: 'Last Status Update',
                            value: updatedDate,
                            isDone: true,
                          ),
                        ],
                        if (resolvedDate != null) ...[
                          const Divider(color: AppColors.border, height: 24),
                          DetailRow(
                            icon: Icons.check_circle,
                            label: 'Resolved and Confirmed On',
                            value: resolvedDate,
                            isDone: true,
                            highlight: true,
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 36),

                  // 7. Delete report action for creators if still pending
                  if (isPending) ...[
                    SecondaryButton(
                      text: 'Cancel and Delete Report',
                      onPressed: () =>
                          _confirmDeleteReport(context, reportProvider),
                      icon: Icons.delete_outline_rounded,
                      isDestructive: true,
                    ),
                    const SizedBox(height: 48),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
