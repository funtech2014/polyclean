import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../providers/schedule_provider.dart';
import '../../providers/bin_provider.dart';
import '../../providers/notification_provider.dart';
import '../../services/reminder_service.dart';
import '../../services/location_service.dart';
import '../../models/report_model.dart';
import '../../models/schedule_model.dart';
import '../../models/bin_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';
import 'user_shell.dart';
import 'user_notifications_screen.dart';
import 'user_report_detail_screen.dart';
import 'user_reports_list_screen.dart';
import '../shared/bin_detail_screen.dart';

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  String? _activeReminderCampus;
  bool _hideReminderBanner = false;

  @override
  void initState() {
    super.initState();
    _checkDailyReminder();
  }

  Future<void> _checkDailyReminder() async {
    try {
      final campus = await ReminderService().evaluateAndMarkReminderQualifies();
      if (campus != null) {
        setState(() {
          _activeReminderCampus = campus;
        });
      }
    } catch (e) {
      print('Home: Reminder check skipped: $e');
    }
  }

  /// Pull-to-refresh: everything on this screen is already live via streams,
  /// so this just re-evaluates the daily reminder and rebuilds — which
  /// re-runs the inline location FutureBuilder for "Bins Near You" too.
  Future<void> _handleRefresh() async {
    await _checkDailyReminder();
    if (mounted) setState(() {});
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final greeting = _getGreeting();

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final scheduleProvider = Provider.of<ScheduleProvider>(
      context,
      listen: false,
    );
    final reportProvider = Provider.of<ReportProvider>(context, listen: false);
    final binProvider = Provider.of<BinProvider>(context, listen: false);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _handleRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Gorgeous Gradient Header
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(28),
                    bottomRight: Radius.circular(28),
                  ),
                  boxShadow: AppSpacing.shadowHeader(),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenHorizontalPadding,
                      8,
                      AppSpacing.screenHorizontalPadding,
                      24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                AppAvatar(
                                  photoUrl: user.photoUrl,
                                  fullName: user.fullName,
                                  radius: 24,
                                ),
                                const SizedBox(width: AppSpacing.s8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      greeting,
                                      style: AppTextStyles.eyebrow.copyWith(
                                        color: Colors.white70,
                                      ),
                                    ),
                                    Text(
                                      user.fullName.split(' ')[0],
                                      style: AppTextStyles.h3.copyWith(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            // Notifications Bell icon with count badge
                            StreamBuilder<int>(
                              stream: Provider.of<NotificationProvider>(
                                context,
                                listen: false,
                              ).streamUnreadCount(user.uid),
                              builder: (context, snapshot) {
                                final count = snapshot.data ?? 0;
                                return Stack(
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.notifications_none_rounded,
                                        color: Colors.white,
                                        size: 28,
                                      ),
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                const UserNotificationsScreen(),
                                          ),
                                        );
                                      },
                                    ),
                                    if (count > 0)
                                      Positioned(
                                        right: 6,
                                        top: 6,
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: const BoxDecoration(
                                            color: AppColors.danger,
                                            shape: BoxShape.circle,
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 16,
                                            minHeight: 16,
                                          ),
                                          child: Text(
                                            count > 9 ? '9+' : count.toString(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: AppColors.sizeBadge,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Let\'s keep FPE campuses green today!',
                          style: AppTextStyles.bodyLarge.copyWith(
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // 2. Upcoming Collection Card
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenHorizontalPadding,
                ),
                child: StreamBuilder<List<ScheduleModel>>(
                  stream: scheduleProvider.streamSchedules(),
                  builder: (context, snapshot) {
                    final schedules = snapshot.data ?? [];
                    final next = scheduleProvider.getNextCollection(schedules);

                    return AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          // Gradient badge gives the card a single focal accent
                          // without tinting the whole surface.
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.primary,
                                  AppColors.primaryDark,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(
                                AppSpacing.iconBadgeRadius,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withOpacity(0.28),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.local_shipping_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'UPCOMING COLLECTION',
                                  style: AppTextStyles.eyebrow.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  next != null
                                      ? '${next.weekday}, ${next.timeSlot}'
                                      : 'No active schedules',
                                  style: AppTextStyles.subhead.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  next != null
                                      ? 'Covering Zone: ${next.zone}'
                                      : 'Admin has not defined any active collection schedules.',
                                  style: AppTextStyles.bodyMediumMuted,
                                  maxLines: 2,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // 3. Dismissible Keep Campus Clean Banner
              if (_activeReminderCampus != null && !_hideReminderBanner) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontalPadding,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.getStatusSurfaceColor('resolved'),
                      borderRadius: BorderRadius.circular(
                        AppSpacing.cardRadius,
                      ),
                      border: Border.all(
                        color: AppColors.success.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.eco_outlined,
                          color: AppColors.success,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'On Campus Alert! 🌿',
                                style: AppTextStyles.subhead.copyWith(
                                  color: AppColors.success,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'You are currently at $_activeReminderCampus. Spot some litter? Report it now and earn clean points!',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.success,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: AppColors.success,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _hideReminderBanner = true;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // 4. Quick Action Tiles (Horizontal Cards)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenHorizontalPadding,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.add_photo_alternate_rounded,
                        accent: AppColors.danger,
                        title: 'Report Waste',
                        subtitle: 'Snap & log litter',
                        onTap: () {
                          context
                              .findAncestorStateOfType<UserShellState>()
                              ?.setTab(1);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.delete_rounded,
                        accent: AppColors.info,
                        title: 'Find Bins',
                        subtitle: 'Navigate to nearest',
                        onTap: () {
                          context
                              .findAncestorStateOfType<UserShellState>()
                              ?.setTab(2);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 5. Bins Near You Section (Moved to Top)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenHorizontalPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Bins Near You',
                      actionText: 'View map',
                      onActionTap: () {
                        context
                            .findAncestorStateOfType<UserShellState>()
                            ?.setTab(2);
                      },
                    ),
                    StreamBuilder<List<ReportModel>>(
                      stream: Provider.of<ReportProvider>(
                        context,
                        listen: false,
                      ).streamAllReports(),
                      builder: (context, reportsSnapshot) {
                        final reports = reportsSnapshot.data ?? [];
                        final binActivityCounts = <String, int>{};
                        for (final r in reports) {
                          final binId = r.binId;
                          if (binId == null) continue;
                          binActivityCounts[binId] =
                              (binActivityCounts[binId] ?? 0) + 1;
                        }

                        return StreamBuilder<List<BinModel>>(
                          stream: binProvider.streamActiveBins(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const LoadingSkeleton(
                                count: 2,
                                height: 80,
                              );
                            }

                            final bins = snapshot.data ?? [];
                            if (bins.isEmpty) {
                              return const EmptyState(
                                icon: Icons.delete_outline_rounded,
                                headline: 'No Active Bins Found',
                                description:
                                    'There are currently no registered waste collection bins near you.',
                                compact: true,
                              );
                            }

                            // Let's sort them using current position of User
                            return FutureBuilder<Position>(
                              future: LocationService()
                                  .getCurrentLocationHelper(),
                              builder: (context, locSnapshot) {
                                List<BinModel> sortedBins = bins;
                                double? currentLat;
                                double? currentLng;

                                if (locSnapshot.hasData) {
                                  currentLat = locSnapshot.data!.latitude;
                                  currentLng = locSnapshot.data!.longitude;
                                  sortedBins = binProvider.sortByProximity(
                                    bins,
                                    currentLat,
                                    currentLng,
                                  );
                                }

                                return GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing:
                                            AppSpacing.cardVerticalGap,
                                        mainAxisSpacing:
                                            AppSpacing.cardVerticalGap,
                                        childAspectRatio: 0.95,
                                      ),
                                  itemCount: sortedBins.length > 4
                                      ? 4
                                      : sortedBins.length,
                                  itemBuilder: (context, index) {
                                    final bin = sortedBins[index];
                                    final activityCount =
                                        binActivityCounts[bin.binId] ?? 0;

                                    return BinGridTile(
                                      name: bin.name,
                                      zone: bin.zone,
                                      fillLevel: bin.fillLevel,
                                      activityCount: activityCount,
                                      distanceLabel:
                                          currentLat != null &&
                                              currentLng != null
                                          ? '${(Geolocator.distanceBetween(currentLat, currentLng, bin.latitude, bin.longitude) / 1000).toStringAsFixed(2)} km away'
                                          : 'Near you',
                                      onTap: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                BinDetailScreen(
                                                  binId: bin.binId,
                                                ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 6. Your Recent Reports Section
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenHorizontalPadding,
                ),
                child: Column(
                  children: [
                    SectionHeader(
                      title: 'Recent Reports',
                      actionText: 'See all',
                      onActionTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const UserReportsListScreen(),
                          ),
                        );
                      },
                    ),
                    StreamBuilder<List<ReportModel>>(
                      stream: reportProvider.streamUserReports(user.uid),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const LoadingSkeleton(count: 2, height: 90);
                        }

                        final reports = snapshot.data ?? [];
                        if (reports.isEmpty) {
                          return EmptyState(
                            icon: Icons.assignment_outlined,
                            headline: 'No reports yet',
                            description:
                                'When you spot waste on campus, report it here to alert the teams.',
                            actionText: 'Report Now',
                            onActionTap: () {
                              context
                                  .findAncestorStateOfType<UserShellState>()
                                  ?.setTab(1);
                            },
                            compact: true,
                          );
                        }

                        return ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: reports.length > 3 ? 3 : reports.length,
                          itemBuilder: (context, index) {
                            final report = reports[index];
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
                                          width: 54,
                                          height: 54,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Container(
                                                width: 54,
                                                height: 54,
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
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}

/// Square-ish shortcut card with a tinted glyph, an accent corner wash, and a
/// trailing arrow — used for the home screen's primary actions.
class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.cardRadiusLg);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.border),
        boxShadow: AppSpacing.shadowSoft,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: accent.withOpacity(0.08),
          highlightColor: accent.withOpacity(0.04),
          child: Stack(
            children: [
              Positioned(
                top: -26,
                right: -26,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withOpacity(0.09),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(
                              AppSpacing.iconBadgeRadius,
                            ),
                          ),
                          child: Icon(icon, color: accent, size: 21),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.arrow_outward_rounded,
                          size: 15,
                          color: accent.withOpacity(0.55),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Text(
                      title,
                      style: AppTextStyles.subhead.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodyMediumMuted,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
