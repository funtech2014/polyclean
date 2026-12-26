import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/auth_provider.dart';
import '../../providers/bin_provider.dart';
import '../../providers/schedule_provider.dart';
import '../../models/bin_model.dart';
import '../../models/schedule_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/location_service.dart';
import '../shared/bin_detail_screen.dart';
import '../../providers/report_provider.dart';
import '../../models/report_model.dart';

class AdminManageScreen extends StatefulWidget {
  final VoidCallback? onMenuPressed;
  const AdminManageScreen({super.key, this.onMenuPressed});

  @override
  State<AdminManageScreen> createState() => _AdminManageScreenState();
}

class _AdminManageScreenState extends State<AdminManageScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _selectedBinStatusFilter = 'ALL'; // 'ALL', 'empty', 'full'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  Widget _buildBinStatusFilterRow(List<BinModel> bins) {
    final emptyCount = bins
        .where((b) => b.fillLevel.toLowerCase() == 'empty')
        .length;
    final fullCount = bins
        .where((b) => b.fillLevel.toLowerCase() == 'full')
        .length;
    final allCount = bins.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontalPadding,
        12,
        AppSpacing.screenHorizontalPadding,
        0,
      ),
      child: Row(
        children:
            [
              {
                'value': 'ALL',
                'label': 'ALL ($allCount)',
                'color': AppColors.primary,
              },
              {
                'value': 'empty',
                'label': 'EMPTY ($emptyCount)',
                'color': AppColors.success,
              },
              {
                'value': 'full',
                'label': 'FULL ($fullCount)',
                'color': AppColors.danger,
              },
            ].map((option) {
              final value = option['value'] as String;
              final label = option['label'] as String;
              final color = option['color'] as Color;
              final isSel = _selectedBinStatusFilter == value;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    label,
                    style: TextStyle(
                      fontSize: AppColors.sizeEyebrow,
                      fontWeight: FontWeight.bold,
                      color: isSel ? Colors.white : color,
                    ),
                  ),
                  selected: isSel,
                  selectedColor: color,
                  backgroundColor: AppColors.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                    side: BorderSide(
                      color: isSel ? Colors.transparent : AppColors.border,
                    ),
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedBinStatusFilter = value;
                      });
                    }
                  },
                ),
              );
            }).toList(),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // 1. ADD / EDIT BIN BOTTOM SHEET FORM
  void _showBinFormSheet({BinModel? existingBin}) {
    final nameController = TextEditingController(text: existingBin?.name);
    final locController = TextEditingController(
      text: existingBin?.locationName,
    );
    final zoneController = TextEditingController(text: existingBin?.zone);
    final latController = TextEditingController(
      text: existingBin?.latitude.toString() ?? '7.7380',
    );
    final lngController = TextEditingController(
      text: existingBin?.longitude.toString() ?? '4.4300',
    );
    String selectedFillLevel = existingBin?.fillLevel ?? 'empty';

    final capacityOptions = [
      'Small (60L)',
      'Medium (120L)',
      'Large (240L)',
      'Extra Large (360L)',
    ];
    String normalizeCapacity(String? cap) {
      if (cap == null) return 'Medium (120L)';
      final clean = cap.trim().toLowerCase();
      if (clean == 'small' || clean == '60l') return 'Small (60L)';
      if (clean == 'medium' || clean == '120l') return 'Medium (120L)';
      if (clean == 'large' || clean == '240l') return 'Large (240L)';
      if (clean == 'extra large' || clean == '360l')
        return 'Extra Large (360L)';
      return cap;
    }

    final normalizedCap = normalizeCapacity(existingBin?.capacity);
    final List<String> dropdownOptions = List.from(capacityOptions);
    if (!dropdownOptions.contains(normalizedCap)) {
      dropdownOptions.add(normalizedCap);
    }
    String selectedCapacity = normalizedCap;
    bool isAcquiringLocation = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return AnimatedPadding(
              duration: const Duration(milliseconds: 150),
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            existingBin == null
                                ? 'ADD CAMPUS BIN'
                                : 'EDIT CAMPUS BIN',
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
                      const SizedBox(height: 12),
                      AppTextField(
                        label: 'Bin Name/Identifier',
                        hintText: 'e.g., Bin Alpha 01',
                        controller: nameController,
                        prefixIcon: Icons.delete_outline,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'Specific Location Description',
                        hintText: 'e.g., Gate 1 walkway under mango tree',
                        controller: locController,
                        prefixIcon: Icons.location_on_outlined,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'Campus Zone Name',
                        hintText: 'e.g., Academic Area, Hostel A',
                        controller: zoneController,
                        prefixIcon: Icons.grid_view_outlined,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('COORDINATES', style: AppTextStyles.eyebrow),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: isAcquiringLocation
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primary,
                                    ),
                                  )
                                : const Icon(
                                    Icons.my_location,
                                    size: 14,
                                    color: AppColors.primary,
                                  ),
                            label: Text(
                              isAcquiringLocation
                                  ? 'Acquiring...'
                                  : 'Use Current Location',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            onPressed: isAcquiringLocation
                                ? null
                                : () async {
                                    setSheetState(() {
                                      isAcquiringLocation = true;
                                    });
                                    try {
                                      final pos = await LocationService()
                                          .getCurrentLocationHelper();
                                      setSheetState(() {
                                        latController.text = pos.latitude
                                            .toStringAsFixed(6);
                                        lngController.text = pos.longitude
                                            .toStringAsFixed(6);
                                      });
                                      if (context.mounted) {
                                        AppSnackbar.showSuccess(
                                          context,
                                          'Acquired current location!',
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        AppSnackbar.showError(
                                          context,
                                          e.toString(),
                                        );
                                      }
                                    } finally {
                                      setSheetState(() {
                                        isAcquiringLocation = false;
                                      });
                                    }
                                  },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              label: 'Latitude Coordinate',
                              hintText: 'e.g., 7.7380',
                              controller: latController,
                              prefixIcon: Icons.map_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AppTextField(
                              label: 'Longitude Coordinate',
                              hintText: 'e.g., 4.4300',
                              controller: lngController,
                              prefixIcon: Icons.map_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AppDropdown<String>(
                        label: 'Bin Capacity',
                        value: selectedCapacity,
                        items: dropdownOptions
                            .map(
                              (cap) => AppDropdownItem<String>(
                                value: cap,
                                label: cap,
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() {
                              selectedCapacity = val;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 14),

                      Text('BIN STATUS', style: AppTextStyles.eyebrow),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'empty',
                            label: Text('Empty'),
                            icon: Icon(Icons.check_circle_outline),
                          ),
                          ButtonSegment(
                            value: 'full',
                            label: Text('Full'),
                            icon: Icon(Icons.delete_sweep_outlined),
                          ),
                        ],
                        selected: {
                          selectedFillLevel.toLowerCase() == 'full'
                              ? 'full'
                              : 'empty',
                        },
                        onSelectionChanged: (selection) {
                          setSheetState(() {
                            selectedFillLevel = selection.first;
                          });
                        },
                      ),

                      const SizedBox(height: 18),
                      Consumer<BinProvider>(
                        builder: (context, binProv, _) {
                          return PrimaryButton(
                            text: existingBin == null
                                ? 'Register Bin'
                                : 'Save Bin Details',
                            isLoading: binProv.isLoading,
                            onPressed: () async {
                              final name = nameController.text.trim();
                              final loc = locController.text.trim();
                              final zone = zoneController.text.trim();
                              final lat =
                                  double.tryParse(latController.text) ?? 7.7380;
                              final lng =
                                  double.tryParse(lngController.text) ?? 4.4300;

                              if (name.isEmpty || loc.isEmpty || zone.isEmpty) {
                                AppSnackbar.showError(
                                  context,
                                  'Please complete all required fields.',
                                );
                                return;
                              }

                              final bin = BinModel(
                                binId: existingBin?.binId ?? const Uuid().v4(),
                                name: name,
                                locationName: loc,
                                latitude: lat,
                                longitude: lng,
                                zone: zone,
                                capacity: selectedCapacity,
                                fillLevel: selectedFillLevel,
                                status: existingBin?.status ?? 'active',
                                lastEmptiedAt: existingBin?.lastEmptiedAt,
                                createdBy:
                                    Provider.of<AuthProvider>(
                                      context,
                                      listen: false,
                                    ).currentUser?.uid ??
                                    'admin',
                                createdAt:
                                    existingBin?.createdAt ?? DateTime.now(),
                              );

                              try {
                                if (existingBin == null) {
                                  await binProv.addBin(bin);
                                  if (context.mounted)
                                    AppSnackbar.showSuccess(
                                      context,
                                      'Campus bin registered!',
                                    );
                                } else {
                                  await binProv.updateBin(bin);
                                  if (context.mounted)
                                    AppSnackbar.showSuccess(
                                      context,
                                      'Campus bin updated!',
                                    );
                                }
                                if (context.mounted) Navigator.pop(context);
                              } catch (e) {
                                if (context.mounted)
                                  AppSnackbar.showError(context, 'Failed: $e');
                              }
                            },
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

  // 2. ADD / EDIT SCHEDULE BOTTOM SHEET FORM
  void _showScheduleFormSheet({ScheduleModel? existingSch}) {
    final zoneController = TextEditingController(text: existingSch?.zone);
    final timeController = TextEditingController(
      text: existingSch?.timeSlot ?? '10:00 AM - 12:00 PM',
    );
    String selectedWeekday = existingSch?.weekday ?? 'Monday';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return AnimatedPadding(
              duration: const Duration(milliseconds: 150),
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            existingSch == null
                                ? 'ADD COLLECTION SCHEDULE'
                                : 'EDIT COLLECTION SCHEDULE',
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
                      const SizedBox(height: 12),
                      AppTextField(
                        label: 'Campus Zone Name',
                        hintText: 'e.g., Hostels, Staff Quarters',
                        controller: zoneController,
                        prefixIcon: Icons.grid_view_outlined,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'Collection Time Slot',
                        hintText: 'e.g., 08:00 AM - 10:00 AM',
                        controller: timeController,
                        prefixIcon: Icons.access_time_outlined,
                      ),
                      const SizedBox(height: 14),

                      AppDropdown<String>(
                        label: 'Collection Weekday',
                        value: selectedWeekday,
                        items:
                            [
                                  'Monday',
                                  'Tuesday',
                                  'Wednesday',
                                  'Thursday',
                                  'Friday',
                                  'Saturday',
                                  'Sunday',
                                ]
                                .map(
                                  (day) => AppDropdownItem<String>(
                                    value: day,
                                    label: day,
                                  ),
                                )
                                .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() {
                              selectedWeekday = val;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 24),

                      Consumer<ScheduleProvider>(
                        builder: (context, schProv, _) {
                          return PrimaryButton(
                            text: existingSch == null
                                ? 'Register Schedule'
                                : 'Save Schedule details',
                            isLoading: schProv.isLoading,
                            onPressed: () async {
                              final zone = zoneController.text.trim();
                              final time = timeController.text.trim();

                              if (zone.isEmpty || time.isEmpty) {
                                AppSnackbar.showError(
                                  context,
                                  'Please fill in all details.',
                                );
                                return;
                              }

                              final sch = ScheduleModel(
                                scheduleId:
                                    existingSch?.scheduleId ??
                                    const Uuid().v4(),
                                zone: zone,
                                weekday: selectedWeekday,
                                timeSlot: time,
                                isActive: existingSch?.isActive ?? true,
                                createdBy:
                                    Provider.of<AuthProvider>(
                                      context,
                                      listen: false,
                                    ).currentUser?.uid ??
                                    'admin',
                                createdAt:
                                    existingSch?.createdAt ?? DateTime.now(),
                              );

                              try {
                                if (existingSch == null) {
                                  await schProv.addSchedule(sch);
                                  if (context.mounted)
                                    AppSnackbar.showSuccess(
                                      context,
                                      'Collection schedule added!',
                                    );
                                } else {
                                  await schProv.updateSchedule(sch);
                                  if (context.mounted)
                                    AppSnackbar.showSuccess(
                                      context,
                                      'Collection schedule updated!',
                                    );
                                }
                                if (context.mounted) Navigator.pop(context);
                              } catch (e) {
                                if (context.mounted)
                                  AppSnackbar.showError(context, 'Failed: $e');
                              }
                            },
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
    final binProvider = Provider.of<BinProvider>(context, listen: false);
    final scheduleProvider = Provider.of<ScheduleProvider>(
      context,
      listen: false,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: widget.onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu),
                onPressed: widget.onMenuPressed,
              )
            : null,
        title: Text('System Operations', style: AppTextStyles.h3),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.muted,
          indicatorColor: AppColors.primary,
          dividerColor: Colors.transparent,
          labelPadding: const EdgeInsets.symmetric(horizontal: 8.0),
          labelStyle: AppTextStyles.eyebrow.copyWith(
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
          // Must mirror labelStyle — without it the unselected tab falls back
          // to the theme's 14px bodyLarge, rendering ~40% wider than the
          // selected tab and clipping the longer label.
          unselectedLabelStyle: AppTextStyles.eyebrow.copyWith(
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
          tabs: const [
            Tab(text: 'CAMPUS BINS'),
            Tab(text: 'COLLECTION SCHEDULES'),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            // TAB 1: CAMPUS BINS DIRECTORY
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
                  stream: binProvider.streamBins(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: LoadingSkeleton(count: 4, height: 80),
                      );
                    }

                    final bins = snapshot.data ?? [];
                    if (bins.isEmpty) {
                      return EmptyState(
                        icon: Icons.delete_sweep_outlined,
                        headline: 'No Physical Bins',
                        description:
                            'No campus bins registered yet. Tap below to map out physical collection nodes.',
                        actionText: 'Register Bin',
                        onActionTap: _showBinFormSheet,
                      );
                    }

                    final filteredBins = _selectedBinStatusFilter == 'ALL'
                        ? bins
                        : bins
                              .where(
                                (bin) =>
                                    bin.fillLevel.toLowerCase() ==
                                    _selectedBinStatusFilter,
                              )
                              .toList();

                    return Scaffold(
                      backgroundColor: Colors.transparent,
                      floatingActionButton: FloatingActionButton.extended(
                        onPressed: () => _showBinFormSheet(),
                        backgroundColor: AppColors.primary,
                        icon: const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                        ),
                        label: Text(
                          'Add Bin',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      body: Column(
                        children: [
                          _buildBinStatusFilterRow(bins),
                          Expanded(
                            child: filteredBins.isEmpty
                                ? EmptyState(
                                    icon: Icons.filter_alt_off_outlined,
                                    headline: 'No Bins Match',
                                    description:
                                        'No campus bins currently have this status.',
                                    actionText: 'Reset Filter',
                                    onActionTap: () => setState(
                                      () => _selectedBinStatusFilter = 'ALL',
                                    ),
                                  )
                                : ListView.builder(
                                    itemCount: filteredBins.length,
                                    padding: const EdgeInsets.all(
                                      AppSpacing.screenHorizontalPadding,
                                    ),
                                    itemBuilder: (context, index) {
                                      final bin = filteredBins[index];
                                      final activityCount =
                                          binActivityCounts[bin.binId] ?? 0;

                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: AppSpacing.cardVerticalGap,
                                        ),
                                        child: AppCard(
                                          padding: const EdgeInsets.all(14),
                                          onTap: () =>
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      BinDetailScreen(
                                                        binId: bin.binId,
                                                      ),
                                                ),
                                              ),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(
                                                  10,
                                                ),
                                                decoration: const BoxDecoration(
                                                  color:
                                                      AppColors.primarySurface,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.delete_outline,
                                                  color: AppColors.primary,
                                                  size: 24,
                                                ),
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      bin.name,
                                                      style: AppTextStyles
                                                          .bodyLarge
                                                          .copyWith(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                    ),
                                                    Text(
                                                      'Zone: ${bin.zone}',
                                                      style: AppTextStyles
                                                          .bodyMediumMuted,
                                                    ),
                                                    Text(
                                                      'Capacity: ${bin.capacity}',
                                                      style: AppTextStyles
                                                          .bodyMediumMuted
                                                          .copyWith(
                                                            fontSize: 11,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Row(
                                                      children: [
                                                        const Icon(
                                                          Icons
                                                              .chat_bubble_outline_rounded,
                                                          size: 12,
                                                          color:
                                                              AppColors.muted,
                                                        ),
                                                        const SizedBox(
                                                          width: 4,
                                                        ),
                                                        Text(
                                                          '$activityCount ${activityCount == 1 ? "activity" : "activities"}',
                                                          style: AppTextStyles
                                                              .bodyMediumMuted
                                                              .copyWith(
                                                                fontSize: 11,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  Row(
                                                    children: [
                                                      IconButton(
                                                        icon: const Icon(
                                                          Icons.edit_outlined,
                                                          color:
                                                              AppColors.primary,
                                                          size: 20,
                                                        ),
                                                        onPressed: () =>
                                                            _showBinFormSheet(
                                                              existingBin: bin,
                                                            ),
                                                      ),
                                                      IconButton(
                                                        icon: const Icon(
                                                          Icons.delete_outline,
                                                          color:
                                                              AppColors.danger,
                                                          size: 20,
                                                        ),
                                                        onPressed: () async {
                                                          final confirm = await showDialog<bool>(
                                                            context: context,
                                                            builder: (ctx) =>
                                                                const ConfirmDialog(
                                                                  title:
                                                                      'DELETE BIN',
                                                                  content:
                                                                      'Permanent action. Delete bin?',
                                                                  isDestructive:
                                                                      true,
                                                                ),
                                                          );
                                                          if (confirm == true) {
                                                            binProvider
                                                                .deleteBin(
                                                                  bin.binId,
                                                                );
                                                            if (context.mounted)
                                                              AppSnackbar.showSuccess(
                                                                context,
                                                                'Bin deleted!',
                                                              );
                                                          }
                                                        },
                                                      ),
                                                    ],
                                                  ),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 4,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          AppColors.getFillLevelSurfaceColor(
                                                            bin.fillLevel,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      bin.fillLevel
                                                          .toUpperCase(),
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            AppColors.getFillLevelColor(
                                                              bin.fillLevel,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),

            // TAB 2: COLLECTION SCHEDULES DIRECTORY
            StreamBuilder<List<ScheduleModel>>(
              stream: scheduleProvider.streamSchedules(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: LoadingSkeleton(count: 4, height: 80),
                  );
                }

                final schedules = snapshot.data ?? [];
                if (schedules.isEmpty) {
                  return EmptyState(
                    icon: Icons.local_shipping_outlined,
                    headline: 'No Collection Schedules',
                    description:
                        'No schedules defined yet. Tap below to schedule routine trash evacuations across campus.',
                    actionText: 'Add Schedule',
                    onActionTap: _showScheduleFormSheet,
                  );
                }

                return Scaffold(
                  backgroundColor: Colors.transparent,
                  floatingActionButton: FloatingActionButton.extended(
                    onPressed: () => _showScheduleFormSheet(),
                    backgroundColor: AppColors.primary,
                    icon: const Icon(Icons.add_rounded, color: Colors.white),
                    label: Text(
                      'Add Schedule',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  body: ListView.builder(
                    itemCount: schedules.length,
                    padding: const EdgeInsets.all(
                      AppSpacing.screenHorizontalPadding,
                    ),
                    itemBuilder: (context, index) {
                      final sch = schedules[index];
                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.cardVerticalGap,
                        ),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: const BoxDecoration(
                                      color: AppColors.primarySurface,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.local_shipping_outlined,
                                      color: AppColors.primary,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Zone: ${sch.zone}',
                                          style: AppTextStyles.bodyLarge
                                              .copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${sch.weekday} · ${sch.timeSlot}',
                                          style: AppTextStyles.bodyMediumMuted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Divider(height: 1, color: AppColors.border),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    sch.isActive ? 'Active' : 'Inactive',
                                    style: AppTextStyles.bodyMediumMuted
                                        .copyWith(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: sch.isActive
                                              ? AppColors.primary
                                              : AppColors.muted,
                                        ),
                                  ),
                                  const SizedBox(width: 8),
                                  Transform.scale(
                                    scale: 0.8,
                                    child: Switch.adaptive(
                                      value: sch.isActive,
                                      activeColor: AppColors.primary,
                                      onChanged: (val) {
                                        scheduleProvider.toggleActive(
                                          sch.scheduleId,
                                          val,
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  IconButton(
                                    constraints: const BoxConstraints(),
                                    padding: const EdgeInsets.all(6),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      color: AppColors.primary,
                                      size: 18,
                                    ),
                                    onPressed: () => _showScheduleFormSheet(
                                      existingSch: sch,
                                    ),
                                  ),
                                  IconButton(
                                    constraints: const BoxConstraints(),
                                    padding: const EdgeInsets.all(6),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: AppColors.danger,
                                      size: 18,
                                    ),
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => const ConfirmDialog(
                                          title: 'DELETE SCHEDULE',
                                          content:
                                              'Permanent action. Delete schedule?',
                                          isDestructive: true,
                                        ),
                                      );
                                      if (confirm == true) {
                                        scheduleProvider.deleteSchedule(
                                          sch.scheduleId,
                                        );
                                        if (context.mounted)
                                          AppSnackbar.showSuccess(
                                            context,
                                            'Schedule deleted!',
                                          );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
