import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../providers/notification_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/supabase/supabase_config.dart';
import '../../core/constants/db_tables.dart';
import '../../core/utils/date_utils.dart';
import '../../widgets/shared_widgets.dart';
import '../user/user_notifications_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final VoidCallback? onMenuPressed;
  const AdminDashboardScreen({super.key, this.onMenuPressed});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  Map<String, int> _statusCounts = {};
  double _avgResolutionHours = 0.0;
  List<double> _weeklyVolumes = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
  bool _localLoading = true;

  @override
  void initState() {
    super.initState();
    // Deferred to after the first frame — calling this synchronously here
    // triggers ReportProvider.notifyListeners() while this widget's own
    // build is still in progress ("setState() called during build").
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDashboardData());
  }

  Future<void> _loadDashboardData() async {
    if (!mounted) return;
    setState(() {
      _localLoading = true;
    });

    try {
      final reportProvider = Provider.of<ReportProvider>(
        context,
        listen: false,
      );
      final counts = await reportProvider.getReportCounts();
      final avgHours = await reportProvider.getAverageResponseTimeHours();
      final vols = await _getWeeklyVolumes();

      if (mounted) {
        setState(() {
          _statusCounts = counts;
          _avgResolutionHours = avgHours;
          _weeklyVolumes = vols;
          _localLoading = false;
        });
      }
    } catch (e) {
      print('Dashboard load error: $e');
      if (mounted) {
        setState(() {
          _localLoading = false;
        });
      }
    }
  }

  Future<List<double>> _getWeeklyVolumes() async {
    try {
      final now = DateTime.now();
      final sevenDaysAgo = now.subtract(const Duration(days: 7));
      final rows = await supabase
          .from(DbTables.reports)
          .select('reportType, createdAt');

      final List<double> vols = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
      for (final data in rows) {
        final createdAt = AppDateUtils.parseDateTime(data['createdAt']);
        if (createdAt != null) {
          if (createdAt.isAfter(sevenDaysAgo)) {
            final idx = createdAt.weekday - 1;
            if (idx >= 0 && idx < 7) {
              vols[idx] += 1.0;
            }
          }
        }
      }
      return vols;
    } catch (e) {
      print('Failed to calculate weekly volumes: $e');
      return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
    }
  }

  Widget _buildNotificationBell(String uid) {
    return StreamBuilder<int>(
      stream: Provider.of<NotificationProvider>(
        context,
        listen: false,
      ).streamUnreadCount(uid),
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return Stack(
          children: [
            IconButton(
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: AppColors.ink,
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const UserNotificationsScreen(),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final int totalReports = _statusCounts.values.fold(
      0,
      (sum, count) => sum + count,
    );
    final int pending = _statusCounts['pending'] ?? 0;
    final int resolved = _statusCounts['resolved'] ?? 0;
    final int inProgress = _statusCounts['in_progress'] ?? 0;

    final maxVal = _weeklyVolumes.isNotEmpty
        ? _weeklyVolumes.reduce((curr, next) => curr > next ? curr : next)
        : 0.0;
    final double maxY = maxVal < 5.0 ? 5.0 : maxVal + 1.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: widget.onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu),
                onPressed: widget.onMenuPressed,
              )
            : null,
        title: Text('Dashboard', style: AppTextStyles.h3),
        elevation: 0,
        actions: [_buildNotificationBell(user.uid), const SizedBox(width: 8)],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _loadDashboardData,
          child: _localLoading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.screenHorizontalPadding),
                  child: LoadingSkeleton(count: 3, height: 160),
                )
              : SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Welcome & Greeting Row
                      Row(
                        children: [
                          AppAvatar(
                            photoUrl: user.photoUrl,
                            fullName: user.fullName,
                            radius: 24,
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'WORKSPACE CONTROL',
                                style: AppTextStyles.eyebrow,
                              ),
                              Text(
                                'Welcome, ${user.fullName.split(' ')[0]}',
                                style: AppTextStyles.h3,
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Metrics Grid (2x2)
                      GridView.count(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: 1.45,
                        children: [
                          StatTile(
                            label: 'Total Reports',
                            value: totalReports.toString(),
                            icon: Icons.assignment_outlined,
                            accentColor: AppColors.primary,
                            compact: true,
                          ),
                          StatTile(
                            label: 'Unassigned',
                            value: pending.toString(),
                            icon: Icons.pending_actions_outlined,
                            accentColor: AppColors.warning,
                            compact: true,
                          ),
                          StatTile(
                            label: 'Resolved',
                            value: resolved.toString(),
                            icon: Icons.check_circle_outline,
                            accentColor: AppColors.success,
                            compact: true,
                          ),
                          StatTile(
                            label: 'Avg Response',
                            value:
                                '${_avgResolutionHours.toStringAsFixed(1)} hrs',
                            icon: Icons.timer_outlined,
                            accentColor: AppColors.info,
                            compact: true,
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Chart 1: FL Chart showing Status Distribution (Pie Chart)
                      SectionHeader(title: 'Reports Distribution'),
                      const SizedBox(height: 10),
                      AppCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 160,
                              child: totalReports == 0
                                  ? Center(
                                      child: Text(
                                        'No reports logged to display metrics',
                                        style: AppTextStyles.bodyMediumMuted,
                                      ),
                                    )
                                  : PieChart(
                                      PieChartData(
                                        sectionsSpace: 4,
                                        centerSpaceRadius: 36,
                                        sections: [
                                          PieChartSectionData(
                                            value: pending.toDouble(),
                                            title: pending > 0
                                                ? '$pending'
                                                : '',
                                            color: AppColors.getStatusColor(
                                              'pending',
                                            ),
                                            radius: 46,
                                            titleStyle: AppTextStyles.bodyMedium
                                                .copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                          ),
                                          PieChartSectionData(
                                            value: inProgress.toDouble(),
                                            title: inProgress > 0
                                                ? '$inProgress'
                                                : '',
                                            color: AppColors.getStatusColor(
                                              'in_progress',
                                            ),
                                            radius: 46,
                                            titleStyle: AppTextStyles.bodyMedium
                                                .copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                          ),
                                          PieChartSectionData(
                                            value: resolved.toDouble(),
                                            title: resolved > 0
                                                ? '$resolved'
                                                : '',
                                            color: AppColors.getStatusColor(
                                              'resolved',
                                            ),
                                            radius: 46,
                                            titleStyle: AppTextStyles.bodyMedium
                                                .copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 12),
                            // Custom Legends
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildLegendDot(
                                  AppColors.getStatusColor('pending'),
                                  'Pending',
                                ),
                                _buildLegendDot(
                                  AppColors.getStatusColor('in_progress'),
                                  'Progress',
                                ),
                                _buildLegendDot(
                                  AppColors.getStatusColor('resolved'),
                                  'Resolved',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Chart 2: FL Bar Chart representing Weekly volume
                      SectionHeader(title: 'Campus Trash Volume'),
                      const SizedBox(height: 10),
                      AppCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'DAILY SUBMISSIONS VOLUME (7 DAYS)',
                              style: AppTextStyles.eyebrow,
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 150,
                              child: BarChart(
                                BarChartData(
                                  alignment: BarChartAlignment.spaceAround,
                                  maxY: maxY,
                                  barTouchData: BarTouchData(enabled: true),
                                  titlesData: FlTitlesData(
                                    show: true,
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        getTitlesWidget:
                                            (double value, TitleMeta meta) {
                                              const days = [
                                                'Mon',
                                                'Tue',
                                                'Wed',
                                                'Thu',
                                                'Fri',
                                                'Sat',
                                                'Sun',
                                              ];
                                              return SideTitleWidget(
                                                meta: meta,
                                                child: Text(
                                                  days[value.toInt() % 7],
                                                  style: AppTextStyles.eyebrow
                                                      .copyWith(fontSize: 9),
                                                ),
                                              );
                                            },
                                      ),
                                    ),
                                    leftTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    rightTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    topTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                  ),
                                  borderData: FlBorderData(show: false),
                                  gridData: const FlGridData(show: false),
                                  barGroups: List.generate(
                                    7,
                                    (index) => _buildBarGroup(
                                      index,
                                      _weeklyVolumes[index],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: AppTextStyles.eyebrow.copyWith(fontSize: 10)),
      ],
    );
  }

  BarChartGroupData _buildBarGroup(int x, double y) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: AppColors.primary,
          width: 12,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(6),
          ),
        ),
      ],
    );
  }
}
