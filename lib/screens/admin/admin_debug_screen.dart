import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/location_service.dart';
import '../../services/campus_service.dart';
import '../../core/supabase/supabase_config.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/db_tables.dart';
import '../../core/utils/geofence_utils.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';

/// One campus polygon evaluated against the current position.
class _CampusEval {
  final String id;
  final String name;
  final List<Map<String, dynamic>> polygon;
  final bool isTest;
  final String status; // INSIDE | NEARBY | OUTSIDE
  final double distanceMetres;

  const _CampusEval({
    required this.id,
    required this.name,
    required this.polygon,
    required this.isTest,
    required this.status,
    required this.distanceMetres,
  });

  bool get matched => status != 'OUTSIDE';
}

class AdminDebugScreen extends StatefulWidget {
  final VoidCallback? onMenuPressed;
  const AdminDebugScreen({super.key, this.onMenuPressed});

  @override
  State<AdminDebugScreen> createState() => _AdminDebugScreenState();
}

class _AdminDebugScreenState extends State<AdminDebugScreen> {
  final _campusService = CampusService();

  double? _lat;
  double? _lng;
  double? _accuracy;
  bool _isLoading = false;
  bool _isBusy = false;
  String _geofenceStatus = 'Retrieving...';
  String? _matchedCampusName;

  /// Campuses read live from Firestore — the exact same source the reminder
  /// and the background worker evaluate against, so this readout reflects real
  /// behaviour rather than a hardcoded copy.
  List<_CampusEval> _campuses = [];

  @override
  void initState() {
    super.initState();
    _refreshCurrentLocation();
  }

  Future<void> _refreshCurrentLocation() async {
    setState(() {
      _isLoading = true;
      _geofenceStatus = 'Locating...';
    });

    try {
      final position = await LocationService().refreshLocation(force: true);
      if (position == null) {
        throw 'Unable to acquire location details. Please ensure GPS is enabled.';
      }

      final evaluations = await _evaluateCampuses(
        position.latitude,
        position.longitude,
      );
      final matched = evaluations.where((c) => c.matched).toList();

      if (!mounted) return;
      setState(() {
        _lat = position.latitude;
        _lng = position.longitude;
        _accuracy = position.accuracy;
        _campuses = evaluations;
        _isLoading = false;

        if (matched.isEmpty) {
          _geofenceStatus = 'OUTSIDE CAMPUS GEOFENCE';
          _matchedCampusName = 'Unknown Location';
        } else {
          final first = matched.first;
          _geofenceStatus = first.status == 'INSIDE'
              ? 'INSIDE GEOFENCE'
              : 'NEARBY GEOFENCE (BUFFERED)';
          _matchedCampusName = first.name;
        }
      });
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Manual location sync completed successfully!',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _geofenceStatus = 'Error retrieving coordinates';
      });
      AppSnackbar.showError(context, 'Location Sync Error: $e');
    }
  }

  /// Runs the position through every configured campus using the same helpers
  /// as [ReminderService], so INSIDE/NEARBY/OUTSIDE here means exactly what it
  /// means to the reminder.
  Future<List<_CampusEval>> _evaluateCampuses(double lat, double lng) async {
    final campuses = await _campusService.getCampuses();
    final results = <_CampusEval>[];

    for (final data in campuses) {
      final polygonList = data['polygon'] as List?;
      if (polygonList == null) continue;

      final polygon = polygonList
          .map((p) => Map<String, dynamic>.from(p as Map))
          .toList();
      final buffer = (data['campusBufferMetres'] as num?)?.toDouble() ?? 0.0;

      final isInside = GeofenceUtils.isPointInPolygon(lat, lng, polygon);
      final distance = GeofenceUtils.distanceToPolygonEdge(lat, lng, polygon);

      results.add(
        _CampusEval(
          id: data['id'] as String,
          name: (data['name'] as String?) ?? 'Campus',
          polygon: polygon,
          isTest: data['isTest'] == true,
          status: isInside
              ? 'INSIDE'
              : (distance <= buffer ? 'NEARBY' : 'OUTSIDE'),
          distanceMetres: distance,
        ),
      );
    }

    // Matched campuses first so the relevant one is easiest to spot.
    results.sort((a, b) {
      if (a.matched != b.matched) return a.matched ? -1 : 1;
      return a.distanceMetres.compareTo(b.distanceMetres);
    });
    return results;
  }

  bool get _testActive => _campuses.any((c) => c.isTest);

  // ---------------------------------------------------------------------------
  // TEST GEOFENCE CONTROLS — developer-only. This block, plus the matching
  // section in CampusService, can be deleted in one pass once testing is done.
  // Neither touches the real Ede document.
  // ---------------------------------------------------------------------------

  Future<void> _useTestLocation() async {
    if (_lat == null || _lng == null) {
      AppSnackbar.showError(
        context,
        'Sync your location first, then try again.',
      );
      return;
    }
    setState(() => _isBusy = true);
    try {
      await _campusService.useTestLocation(_lat!, _lng!);
      if (mounted)
        AppSnackbar.showSuccess(
          context,
          'Geofence now set to your current location.',
        );
      await _refreshCurrentLocation();
    } catch (e) {
      if (mounted)
        AppSnackbar.showError(context, 'Failed to set test geofence: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _useEdeCampus() async {
    setState(() => _isBusy = true);
    try {
      await _campusService.useEdeCampus();
      if (mounted)
        AppSnackbar.showSuccess(
          context,
          'Restored the real Ede campus geofence.',
        );
      await _refreshCurrentLocation();
    } catch (e) {
      if (mounted)
        AppSnackbar.showError(context, 'Failed to restore Ede campus: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// The daily reminder is locked by a `lastRemindedOn` stamp *and* a
  /// per-device SharedPreferences key, so it only fires once a day. Clearing
  /// both makes it immediately re-testable.
  Future<void> _resetTodaysReminder() async {
    setState(() => _isBusy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('local_last_reminded_on');

      final users = await supabase
          .from(DbTables.profiles)
          .update({'lastRemindedOn': null})
          .eq('role', AppConstants.roleUser)
          .select('id');

      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Daily reminder unlocked for ${users.length} user(s).',
        );
      }
    } catch (e) {
      if (mounted)
        AppSnackbar.showError(context, 'Failed to reset reminder: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Widget _buildTestGeofenceSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'Geofence Source', eyebrow: 'TESTING CONTROLS'),
        const SizedBox(height: 12),
        if (_testActive) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warning.withOpacity(0.10),
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              border: Border.all(color: AppColors.warning.withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Test geofence is ACTIVE. Reminders trigger at your current location, not Ede. '
                    'Tap "Use Ede Campus" when you are done testing.',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                text: 'Use Test Location',
                icon: Icons.my_location_rounded,
                onPressed: _isBusy ? null : _useTestLocation,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryButton(
                text: 'Use Ede Campus',
                icon: Icons.school_outlined,
                onPressed: _isBusy ? null : _useEdeCampus,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SecondaryButton(
          text: "Reset Today's Reminder",
          icon: Icons.restart_alt_rounded,
          onPressed: _isBusy ? null : _resetTodaysReminder,
        ),
      ],
    );
  }

  Widget _buildCampusCard(_CampusEval campus) {
    final color = campus.status == 'INSIDE'
        ? AppColors.success
        : (campus.status == 'NEARBY' ? AppColors.warning : AppColors.muted);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.cardVerticalGap),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    campus.name,
                    style: AppTextStyles.subhead.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                  ),
                  child: Text(
                    campus.status,
                    style: AppTextStyles.eyebrow.copyWith(
                      color: color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              campus.isTest
                  ? 'Temporary test geofence'
                  : 'Document: ${campus.id}',
              style: AppTextStyles.bodyMediumMuted,
            ),
            const Divider(color: AppColors.border, height: 20),
            DetailRow(
              label: 'DISTANCE TO EDGE',
              value: '${campus.distanceMetres.toStringAsFixed(1)} m',
            ),
            const SizedBox(height: 10),
            Text('BOUNDARY VERTICES', style: AppTextStyles.eyebrow),
            const SizedBox(height: 8),
            ...campus.polygon.asMap().entries.map((entry) {
              final idx = entry.key + 1;
              final vertex = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: AppColors.primarySurface,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$idx',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Lat: ${vertex['latitude']}  ,  Lng: ${vertex['longitude']}',
                        style: AppTextStyles.bodyLarge,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Geofencing Debug', style: AppTextStyles.h3),
        leading: widget.onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu),
                onPressed: widget.onMenuPressed,
              )
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontalPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header description
              Text('Satellite Telemetry Panel 🛰️', style: AppTextStyles.h2),
              const SizedBox(height: 4),
              Text(
                'Monitor active geofence coordinate tracking, check boundary polygon vertices, and force manual location synchronization.',
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: 24),

              // 1. Live Coordinates Status Card
              _isLoading
                  ? const LoadingSkeleton(count: 1, height: 160)
                  : AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'LIVE TELEMETRY READOUT',
                                style: AppTextStyles.eyebrow.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: AppColors.success,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          DetailRow(
                            label: 'CURRENT LATITUDE',
                            value: _lat?.toString() ?? 'N/A',
                          ),
                          const SizedBox(height: 10),
                          DetailRow(
                            label: 'CURRENT LONGITUDE',
                            value: _lng?.toString() ?? 'N/A',
                          ),
                          const SizedBox(height: 10),
                          DetailRow(
                            label: 'TELEMETRY ACCURACY',
                            value: _accuracy != null
                                ? '${_accuracy!.toStringAsFixed(1)} metres'
                                : 'N/A',
                          ),
                          const Divider(color: AppColors.border, height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'GEOFENCE STATUS:',
                                style: AppTextStyles.eyebrow,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _geofenceStatus.contains('INSIDE')
                                      ? AppColors.success.withOpacity(0.1)
                                      : AppColors.danger.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _geofenceStatus,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: _geofenceStatus.contains('INSIDE')
                                        ? AppColors.success
                                        : AppColors.danger,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_matchedCampusName != null) ...[
                            const SizedBox(height: 6),
                            DetailRow(
                              label: 'CAMPUS MATCHED',
                              value: _matchedCampusName!,
                            ),
                          ],
                        ],
                      ),
                    ),

              const SizedBox(height: 18),

              // Trigger manual refresh action
              PrimaryButton(
                text: 'Sync Satellite Location',
                isLoading: _isLoading,
                onPressed: _refreshCurrentLocation,
                icon: Icons.sync_rounded,
              ),

              const SizedBox(height: 28),

              // 2. Test/Ede geofence controls
              _buildTestGeofenceSection(),

              const SizedBox(height: 28),

              // 3. Live campus polygons straight from Firestore
              SectionHeader(
                title: 'Configured Campuses',
                eyebrow: 'GEOFENCE SOURCE (SUPABASE)',
              ),
              const SizedBox(height: 12),
              if (_isLoading)
                const LoadingSkeleton(count: 2, height: 120)
              else if (_campuses.isEmpty)
                const EmptyState(
                  icon: Icons.public_off_outlined,
                  headline: 'No campuses configured',
                  description:
                      'No geofence polygons exist yet. Tap "Use Ede Campus" to create the default one.',
                  compact: true,
                )
              else
                ..._campuses.map(_buildCampusCard),

              const SizedBox(height: 28),

              // 4. Background service settings
              SectionHeader(
                title: 'Background Process Monitor',
                eyebrow: 'TELEMETRY STATUS',
              ),
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    _buildStatusTile(
                      'Background Engine',
                      'Workmanager PeriodicTask',
                      isOk: true,
                    ),
                    const Divider(color: AppColors.border, height: 1),
                    _buildStatusTile(
                      'Execution Interval',
                      '15 Minutes (System Periodic Limit)',
                      isOk: true,
                    ),
                    const Divider(color: AppColors.border, height: 1),
                    _buildStatusTile(
                      'Wakeup Lock status',
                      'Deduplicated Lock active',
                      isOk: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusTile(String title, String subtitle, {bool isOk = true}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        title,
        style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(subtitle, style: AppTextStyles.bodyMediumMuted),
      trailing: Icon(
        isOk ? Icons.check_circle_outline : Icons.error_outline,
        color: isOk ? AppColors.success : AppColors.danger,
      ),
    );
  }
}
