import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/report_provider.dart';
import '../../models/report_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';

class AdminReportsScreen extends StatefulWidget {
  final VoidCallback? onMenuPressed;
  const AdminReportsScreen({super.key, this.onMenuPressed});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  final _searchController = TextEditingController();
  String _selectedStatus =
      'ALL'; // 'ALL', 'pending', 'in_progress', 'resolved', 'rejected'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showStatusUpdateSheet(ReportModel report) {
    final noteController = TextEditingController(text: report.adminNote);
    final crewController = TextEditingController(text: report.assignedTo);
    String activeStatus = report.status;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return AnimatedPadding(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(
                    AppSpacing.screenHorizontalPadding,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'UPDATE REPORT',
                            style: AppTextStyles.eyebrow.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                      Text(report.title, style: AppTextStyles.h3),
                      const SizedBox(height: 16),

                      // Status Picker Pills
                      Text('WORKFLOW STATUS', style: AppTextStyles.eyebrow),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            [
                              'pending',
                              'in_progress',
                              'resolved',
                              'rejected',
                            ].map((st) {
                              final isSel = activeStatus == st;
                              final col = AppColors.getStatusColor(st);
                              final bg = AppColors.getStatusSurfaceColor(st);

                              return ChoiceChip(
                                label: Text(
                                  st.replaceAll('_', ' ').toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isSel ? Colors.white : col,
                                  ),
                                ),
                                selected: isSel,
                                selectedColor: col,
                                backgroundColor: bg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.chipRadius,
                                  ),
                                  side: BorderSide(color: col.withOpacity(0.3)),
                                ),
                                onSelected: (selected) {
                                  if (selected) {
                                    setSheetState(() {
                                      activeStatus = st;
                                    });
                                  }
                                },
                              );
                            }).toList(),
                      ),
                      const SizedBox(height: 18),

                      // Assign Crew Input
                      AppTextField(
                        label: 'Assign Cleaning Crew',
                        hintText: 'e.g., Crew Alpha, John and Tunde',
                        controller: crewController,
                        prefixIcon: Icons.engineering_outlined,
                      ),
                      const SizedBox(height: 18),

                      // Admin Note Input
                      AppTextField(
                        label: 'Internal/External Admin Action Note',
                        hintText:
                            'Provide updates regarding trash cleaning status...',
                        controller: noteController,
                        maxLines: 2,
                        prefixIcon: Icons.rate_review_outlined,
                      ),
                      const SizedBox(height: 24),

                      // Save Button with spinner
                      Consumer<ReportProvider>(
                        builder: (context, reportProv, _) {
                          return PrimaryButton(
                            text: 'Save & Dispatch Alerts',
                            isLoading: reportProv.isLoading,
                            onPressed: () async {
                              try {
                                await reportProv.updateStatus(
                                  report.reportId,
                                  activeStatus,
                                  assignedTo:
                                      crewController.text.trim().isNotEmpty
                                      ? crewController.text.trim()
                                      : null,
                                  adminNote:
                                      noteController.text.trim().isNotEmpty
                                      ? noteController.text.trim()
                                      : null,
                                );
                                if (context.mounted) {
                                  Navigator.pop(context); // Close bottom sheet
                                  AppSnackbar.showSuccess(
                                    context,
                                    'Report status updated successfully!',
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  AppSnackbar.showError(
                                    context,
                                    'Update failed: $e',
                                  );
                                }
                              }
                            },
                            icon: Icons.done_all_rounded,
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final reportProvider = Provider.of<ReportProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: widget.onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu),
                onPressed: widget.onMenuPressed,
              )
            : null,
        title: Text('Manage Reports', style: AppTextStyles.h3),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search and Status Filters
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontalPadding,
                vertical: 12,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: AppSpacing.shadowTight,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search reports by title, reporter, or zone...',
                      prefixIcon: const Icon(
                        Icons.search,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Horizontal Scroll Status Chips
                  SizedBox(
                    height: 30,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children:
                          [
                            'ALL',
                            'pending',
                            'in_progress',
                            'resolved',
                            'rejected',
                          ].map((st) {
                            final isSel = _selectedStatus == st;
                            final col = st == 'ALL'
                                ? AppColors.primary
                                : AppColors.getStatusColor(st);

                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(
                                  st.replaceAll('_', ' ').toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isSel ? Colors.white : col,
                                  ),
                                ),
                                selected: isSel,
                                selectedColor: col,
                                backgroundColor: AppColors.background,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.chipRadius,
                                  ),
                                  side: BorderSide(color: col.withOpacity(0.3)),
                                ),
                                onSelected: (selected) {
                                  if (selected) {
                                    setState(() {
                                      _selectedStatus = st;
                                    });
                                  }
                                },
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            // Main Reports List Streamed
            Expanded(
              child: StreamBuilder<List<ReportModel>>(
                stream: reportProvider.streamAllReports(
                  status: _selectedStatus == 'ALL' ? null : _selectedStatus,
                ),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(
                        AppSpacing.screenHorizontalPadding,
                      ),
                      child: LoadingSkeleton(count: 4, height: 110),
                    );
                  }

                  final reports = snapshot.data ?? [];

                  // Apply search query
                  final query = _searchController.text.toLowerCase();
                  final filtered = reports.where((r) {
                    return r.title.toLowerCase().contains(query) ||
                        r.description.toLowerCase().contains(query) ||
                        r.reporterName.toLowerCase().contains(query) ||
                        r.locationName.toLowerCase().contains(query);
                  }).toList();

                  if (filtered.isEmpty) {
                    return EmptyState(
                      icon: Icons.checklist_rtl_rounded,
                      headline: 'No Reports Found',
                      description:
                          'There are currently no matching waste reports logged under this specific filter category.',
                      actionText: 'Clear Query',
                      onActionTap: () {
                        setState(() {
                          _searchController.clear();
                          _selectedStatus = 'ALL';
                        });
                      },
                    );
                  }

                  return ListView.builder(
                    itemCount: filtered.length,
                    padding: const EdgeInsets.all(
                      AppSpacing.screenHorizontalPadding,
                    ),
                    itemBuilder: (context, index) {
                      final report = filtered[index];
                      final formattedDate = DateFormat(
                        'MMM dd, yyyy · hh:mm a',
                      ).format(report.createdAt);

                      final priorityColor =
                          report.priority.toLowerCase() == 'high'
                          ? AppColors.danger
                          : (report.priority.toLowerCase() == 'medium'
                                ? AppColors.warning
                                : AppColors.muted);
                      final priorityBg = priorityColor.withOpacity(0.08);

                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.cardVerticalGap,
                        ),
                        child: AppCard(
                          status: report.status,
                          onTap: () => _showStatusUpdateSheet(report),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. Header: Title and Priority Badge
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      report.title,
                                      style: AppTextStyles.bodyLarge.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ink,
                                        fontSize: 16,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: priorityBg,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: priorityColor.withOpacity(0.15),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      report.priority.toUpperCase(),
                                      style: AppTextStyles.eyebrow.copyWith(
                                        color: priorityColor,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // 2. Middle Content Row (Image + Meta Details)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Left side thumbnail/placeholder
                                  if (report.imageUrl != null &&
                                      report.imageUrl!.trim().isNotEmpty)
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        report.imageUrl!,
                                        width: 72,
                                        height: 72,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 72,
                                          height: 72,
                                          decoration: BoxDecoration(
                                            color: AppColors.border.withOpacity(
                                              0.5,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: AppColors.border,
                                              width: 1,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.broken_image_outlined,
                                            size: 24,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      width: 72,
                                      height: 72,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        gradient: LinearGradient(
                                          colors: [
                                            AppColors.border.withOpacity(0.3),
                                            AppColors.border.withOpacity(0.6),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        border: Border.all(
                                          color: AppColors.border,
                                          width: 1,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.restore_from_trash_outlined,
                                        size: 28,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  const SizedBox(width: 14),

                                  // Right side meta data column
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // Reporter row
                                        Row(
                                          children: [
                                            AppAvatar(
                                              photoUrl: report.reporterPhotoUrl,
                                              fullName: report.reporterName,
                                              radius: 9,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                '${report.reporterName} (${report.reporterPhone})',
                                                style: AppTextStyles
                                                    .bodyMediumMuted
                                                    .copyWith(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),

                                        // Location row
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Padding(
                                              padding: EdgeInsets.only(
                                                top: 1.0,
                                              ),
                                              child: Icon(
                                                Icons.location_on_outlined,
                                                size: 12,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                            const SizedBox(width: 3),
                                            Expanded(
                                              child: Text(
                                                report.locationName,
                                                style: AppTextStyles
                                                    .bodyMediumMuted
                                                    .copyWith(fontSize: 12),
                                              ),
                                            ),
                                          ],
                                        ),

                                        // Crew Assignment Badge (Call to Action / Visual status indicator)
                                        if (report.assignedTo != null &&
                                            report.assignedTo!
                                                .trim()
                                                .isNotEmpty)
                                          Container(
                                            margin: const EdgeInsets.only(
                                              top: 8,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary
                                                  .withOpacity(0.06),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: AppColors.primary
                                                    .withOpacity(0.12),
                                                width: 1,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.engineering_outlined,
                                                  size: 12,
                                                  color: AppColors.primary,
                                                ),
                                                const SizedBox(width: 4),
                                                Flexible(
                                                  child: Text(
                                                    'Crew: ${report.assignedTo}',
                                                    style: AppTextStyles
                                                        .bodyMediumPrimary
                                                        .copyWith(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        else
                                          Container(
                                            margin: const EdgeInsets.only(
                                              top: 8,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.warning
                                                  .withOpacity(0.06),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: AppColors.warning
                                                    .withOpacity(0.12),
                                                width: 1,
                                              ),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.warning_amber_rounded,
                                                  size: 12,
                                                  color: AppColors.warning,
                                                ),
                                                SizedBox(width: 4),
                                                Text(
                                                  'Unassigned · Tap to Assign',
                                                  style: TextStyle(
                                                    color: AppColors.warning,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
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
                              const SizedBox(height: 12),
                              const Divider(color: AppColors.border, height: 1),
                              const SizedBox(height: 10),

                              // 3. Footer row: Date and StatusChip
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.access_time_rounded,
                                        size: 12,
                                        color: AppColors.muted,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        formattedDate,
                                        style: AppTextStyles.bodyMediumMuted
                                            .copyWith(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                  StatusChip(status: report.status),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
