import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/report_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../widgets/shared_widgets.dart';
import 'user_report_detail_screen.dart';
import 'user_shell.dart';

class UserReportsListScreen extends StatefulWidget {
  const UserReportsListScreen({super.key});

  @override
  State<UserReportsListScreen> createState() => _UserReportsListScreenState();
}

class _UserReportsListScreenState extends State<UserReportsListScreen> {
  final _searchController = TextEditingController();
  String _selectedStatus =
      'ALL'; // 'ALL', 'pending', 'in_progress', 'resolved', 'rejected'
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedStatus = 'ALL';
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final reportProvider = Provider.of<ReportProvider>(context, listen: false);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('My Reports', style: AppTextStyles.h3),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: StreamBuilder<List<ReportModel>>(
          stream: reportProvider.streamUserReports(user.uid),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final allReports = snapshot.data ?? [];

            // If the user has absolutely no reports yet
            if (allReports.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(top: 40.0),
                child: EmptyState(
                  icon: Icons.assignment_outlined,
                  headline: 'No reports yet',
                  description:
                      'When you spot waste on campus, report it here to alert the teams.',
                  actionText: 'Report Now',
                  onActionTap: () {
                    Navigator.pop(context); // Go back to Home Shell
                    // Locate and switch tab on the active UserShell
                    context.findAncestorStateOfType<UserShellState>()?.setTab(
                      1,
                    );
                  },
                ),
              );
            }

            // Dynamic count aggregates
            final int countAll = allReports.length;
            final int countPending = allReports
                .where((r) => r.status.toLowerCase() == 'pending')
                .length;
            final int countInProgress = allReports
                .where(
                  (r) =>
                      r.status.toLowerCase() == 'in_progress' ||
                      r.status.toLowerCase() == 'in progress',
                )
                .length;
            final int countResolved = allReports
                .where((r) => r.status.toLowerCase() == 'resolved')
                .length;
            final int countRejected = allReports
                .where((r) => r.status.toLowerCase() == 'rejected')
                .length;

            // Apply filters
            final filteredReports = allReports.where((report) {
              // 1. Status Filter
              if (_selectedStatus != 'ALL') {
                final reportStatus = report.status.toLowerCase();
                if (_selectedStatus == 'in_progress') {
                  if (reportStatus != 'in_progress' &&
                      reportStatus != 'in progress') {
                    return false;
                  }
                } else if (reportStatus != _selectedStatus.toLowerCase()) {
                  return false;
                }
              }

              // 2. Search Query Filter
              if (_searchQuery.isNotEmpty) {
                final title = report.title.toLowerCase();
                final desc = report.description.toLowerCase();
                final loc = report.locationName.toLowerCase();
                if (!title.contains(_searchQuery) &&
                    !desc.contains(_searchQuery) &&
                    !loc.contains(_searchQuery)) {
                  return false;
                }
              }

              return true;
            }).toList();

            return Column(
              children: [
                // Search and Filters Header Pane
                Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenHorizontalPadding,
                    12,
                    AppSpacing.screenHorizontalPadding,
                    16,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    boxShadow: AppSpacing.shadowTight,
                  ),
                  child: Column(
                    children: [
                      // Elegant Search Bar with suffix clear action
                      TextField(
                        controller: _searchController,
                        style: AppTextStyles.bodyLarge,
                        decoration: InputDecoration(
                          hintText:
                              'Search by title, details or campus spot...',
                          prefixIcon: const Icon(
                            Icons.search,
                            color: AppColors.muted,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.cancel_rounded,
                                    color: AppColors.muted,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                  },
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Horizontal Scrollable Status Chips
                      SizedBox(
                        height: 38,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          children: [
                            _buildFilterChip(
                              'ALL',
                              countAll,
                              AppColors.primary,
                            ),
                            _buildFilterChip(
                              'pending',
                              countPending,
                              AppColors.warning,
                            ),
                            _buildFilterChip(
                              'in_progress',
                              countInProgress,
                              AppColors.info,
                            ),
                            _buildFilterChip(
                              'resolved',
                              countResolved,
                              AppColors.success,
                            ),
                            _buildFilterChip(
                              'rejected',
                              countRejected,
                              AppColors.danger,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // List Area
                Expanded(
                  child: filteredReports.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.only(top: 48.0),
                          child: EmptyState(
                            icon: Icons.search_off_rounded,
                            headline: 'No matching reports',
                            description:
                                'No reports found for the selected status or search query.',
                            actionText: 'Clear Filters',
                            onActionTap: _clearFilters,
                            compact: true,
                          ),
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.screenHorizontalPadding,
                            vertical: 16,
                          ),
                          itemCount: filteredReports.length,
                          itemBuilder: (context, index) {
                            final report = filteredReports[index];
                            final formattedDate = DateFormat(
                              'MMM dd, yyyy · hh:mm a',
                            ).format(report.createdAt);

                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.cardVerticalGap,
                              ),
                              child: AppCard(
                                status: report.status,
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          UserReportDetailScreen(
                                            reportId: report.reportId,
                                          ),
                                    ),
                                  );
                                },
                                child: Row(
                                  children: [
                                    if (report.imageUrl != null &&
                                        report.imageUrl!.trim().isNotEmpty) ...[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.iconBadgeRadius,
                                        ),
                                        child: Image.network(
                                          report.imageUrl!,
                                          width: 58,
                                          height: 58,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (
                                                context,
                                                error,
                                                stackTrace,
                                              ) => Container(
                                                width: 58,
                                                height: 58,
                                                color: AppColors.surfaceAlt,
                                                child: const Icon(
                                                  Icons.broken_image_outlined,
                                                  size: 20,
                                                  color: AppColors.muted,
                                                ),
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  report.title,
                                                  style: AppTextStyles.bodyLarge
                                                      .copyWith(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: AppColors.ink,
                                                      ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              PriorityChip(
                                                priority: report.priority,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            report.description,
                                            style:
                                                AppTextStyles.bodyMediumMuted,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                formattedDate,
                                                style: AppTextStyles
                                                    .bodyMediumMuted
                                                    .copyWith(
                                                      fontSize:
                                                          AppColors.sizeEyebrow,
                                                    ),
                                              ),
                                              StatusChip(status: report.status),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildFilterChip(String statusKey, int count, Color statusColor) {
    final isSelected = _selectedStatus == statusKey;
    final label = statusKey == 'ALL'
        ? 'ALL'
        : statusKey.replaceAll('_', ' ').toUpperCase();

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(
          '$label ($count)',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : statusColor,
          ),
        ),
        selected: isSelected,
        selectedColor: statusColor,
        backgroundColor: AppColors.getStatusSurfaceColor(statusKey),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
          side: BorderSide(
            color: isSelected
                ? Colors.transparent
                : statusColor.withOpacity(0.3),
            width: 1,
          ),
        ),
        onSelected: (selected) {
          if (selected) {
            setState(() {
              _selectedStatus = statusKey;
            });
          }
        },
      ),
    );
  }
}
