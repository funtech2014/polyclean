import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/bin_provider.dart';
import '../../models/bin_model.dart';
import '../../services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../shared/bin_detail_screen.dart';
import '../../providers/report_provider.dart';
import '../../models/report_model.dart';
import '../../widgets/shared_widgets.dart';

enum ViewMode { list, map }

class UserBinsScreen extends StatefulWidget {
  const UserBinsScreen({super.key});

  @override
  State<UserBinsScreen> createState() => _UserBinsScreenState();
}

class _UserBinsScreenState extends State<UserBinsScreen> {
  final _searchController = TextEditingController();
  String _selectedStatusFilter = 'ALL'; // 'ALL', 'empty', 'full'
  ViewMode _viewMode = ViewMode.list;

  double? _userLat;
  double? _userLng;

  final MapController _mapController = MapController();
  bool _mapReady = false;
  // Tracks which set of bins the camera was last fitted to, so we only
  // re-fit when the visible bin list actually changes (new bin, filter
  // change) rather than on every stream rebuild.
  String _lastFitSignature = '';

  // Created once and reused across every build() — creating this inline in
  // build() would open a brand-new realtime listener (and tear down/recreate
  // the map in map mode) every time _getUserLocation() resolves and
  // calls setState().
  late final Stream<List<BinModel>> _binsStream;

  @override
  void initState() {
    super.initState();
    _binsStream = Provider.of<BinProvider>(
      context,
      listen: false,
    ).streamActiveBins();
    _getUserLocation();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _getUserLocation() async {
    try {
      final loc = await LocationService().getCurrentLocationHelper();
      setState(() {
        _userLat = loc.latitude;
        _userLng = loc.longitude;
      });
    } catch (_) {}
  }

  void _openBinDetail(BinModel bin) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => BinDetailScreen(binId: bin.binId),
      ),
    );
  }

  /// Moves the camera so every currently-visible bin (plus the user's own
  /// location, if known) fits on screen — the map's initial center/zoom
  /// only applies once, so bins outside that first viewport were previously
  /// plotted but never actually visible.
  void _fitMapToBins(List<BinModel> bins) {
    if (!_mapReady || bins.isEmpty) return;

    double minLat = bins.first.latitude, maxLat = bins.first.latitude;
    double minLng = bins.first.longitude, maxLng = bins.first.longitude;
    for (final bin in bins) {
      if (bin.latitude < minLat) minLat = bin.latitude;
      if (bin.latitude > maxLat) maxLat = bin.latitude;
      if (bin.longitude < minLng) minLng = bin.longitude;
      if (bin.longitude > maxLng) maxLng = bin.longitude;
    }
    if (_userLat != null && _userLng != null) {
      if (_userLat! < minLat) minLat = _userLat!;
      if (_userLat! > maxLat) maxLat = _userLat!;
      if (_userLng! < minLng) minLng = _userLng!;
      if (_userLng! > maxLng) maxLng = _userLng!;
    }

    // Pad unconditionally so a single bin (or several sharing one exact
    // coordinate) never produces a zero-area bounds.
    const pad = 0.0015; // roughly 150m
    final bounds = LatLngBounds(
      ll.LatLng(minLat - pad, minLng - pad),
      ll.LatLng(maxLat + pad, maxLng + pad),
    );
    _mapController.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(48)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final binProvider = Provider.of<BinProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Campus Bins', style: AppTextStyles.h3),
        actions: [
          IconButton(
            icon: Icon(
              _viewMode == ViewMode.list
                  ? Icons.map_outlined
                  : Icons.list_alt_rounded,
              color: AppColors.primary,
            ),
            onPressed: () {
              setState(() {
                _viewMode = _viewMode == ViewMode.list
                    ? ViewMode.map
                    : ViewMode.list;
              });
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Sticky Search & Filter Header
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontalPadding,
                vertical: 8,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: AppSpacing.shadowTight,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search Input
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search bins by name or location...',
                      prefixIcon: const Icon(
                        Icons.search,
                        color: AppColors.muted,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.clear,
                                color: AppColors.muted,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Bin Status Filter Chips (ALL / EMPTY / FULL)
                  Row(
                    children:
                        [
                          {
                            'value': 'ALL',
                            'label': 'ALL',
                            'color': AppColors.primary,
                          },
                          {
                            'value': 'empty',
                            'label': 'EMPTY',
                            'color': AppColors.success,
                          },
                          {
                            'value': 'full',
                            'label': 'FULL',
                            'color': AppColors.danger,
                          },
                        ].map((option) {
                          final value = option['value'] as String;
                          final label = option['label'] as String;
                          final color = option['color'] as Color;
                          final isSel = _selectedStatusFilter == value;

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
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.chipRadius,
                                ),
                                side: BorderSide(
                                  color: isSel
                                      ? Colors.transparent
                                      : AppColors.border,
                                ),
                              ),
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() {
                                    _selectedStatusFilter = value;
                                  });
                                }
                              },
                            ),
                          );
                        }).toList(),
                  ),
                ],
              ),
            ),

            // Active View Mode area
            Expanded(
              child: StreamBuilder<List<ReportModel>>(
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
                    stream: _binsStream,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.all(
                            AppSpacing.screenHorizontalPadding,
                          ),
                          child: LoadingSkeleton(count: 4, height: 90),
                        );
                      }

                      final bins = snapshot.data ?? [];

                      // Apply search and status filters
                      final query = _searchController.text.toLowerCase();
                      final filteredBins = bins.where((bin) {
                        final matchesSearch =
                            bin.name.toLowerCase().contains(query) ||
                            bin.locationName.toLowerCase().contains(query);
                        final matchesStatus =
                            _selectedStatusFilter == 'ALL' ||
                            bin.fillLevel.toLowerCase() ==
                                _selectedStatusFilter;
                        return matchesSearch && matchesStatus;
                      }).toList();

                      if (filteredBins.isEmpty) {
                        return EmptyState(
                          icon: Icons.delete_sweep_outlined,
                          headline: 'No Bins Found',
                          description:
                              'We couldn\'t find any active waste bins matching your current query or filters.',
                          actionText: 'Reset Filters',
                          onActionTap: () {
                            setState(() {
                              _searchController.clear();
                              _selectedStatusFilter = 'ALL';
                            });
                          },
                        );
                      }

                      // Sort by distance if user location is available
                      List<BinModel> sortedBins = filteredBins;
                      if (_userLat != null && _userLng != null) {
                        sortedBins = binProvider.sortByProximity(
                          filteredBins,
                          _userLat!,
                          _userLng!,
                        );
                      }

                      if (_viewMode == ViewMode.list) {
                        // 1. Grid View Mode — the bin list itself is already
                        // live via Realtime, so pull-to-refresh here re-fetches
                        // the user's own location instead (used for sorting
                        // and distance labels).
                        return RefreshIndicator(
                          color: AppColors.primary,
                          onRefresh: _getUserLocation,
                          child: GridView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(
                              AppSpacing.screenHorizontalPadding,
                            ),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: AppSpacing.cardVerticalGap,
                                  mainAxisSpacing: AppSpacing.cardVerticalGap,
                                  childAspectRatio: 0.95,
                                ),
                            itemCount: sortedBins.length,
                            itemBuilder: (context, index) {
                              final bin = sortedBins[index];
                              final distance =
                                  _userLat != null && _userLng != null
                                  ? Geolocator.distanceBetween(
                                      _userLat!,
                                      _userLng!,
                                      bin.latitude,
                                      bin.longitude,
                                    )
                                  : null;
                              final activityCount =
                                  binActivityCounts[bin.binId] ?? 0;

                              return BinGridTile(
                                name: bin.name,
                                zone: bin.zone,
                                fillLevel: bin.fillLevel,
                                activityCount: activityCount,
                                distanceLabel: distance != null
                                    ? '${(distance / 1000).toStringAsFixed(2)} km away'
                                    : null,
                                onTap: () => _openBinDetail(bin),
                              );
                            },
                          ),
                        );
                      } else {
                        // 2. OpenStreetMap View Mode — each bin's name rides
                        // directly on the map inside a labelled pill marker
                        // with a coloured bin icon (green = empty, red =
                        // full); tapping opens the bin's full detail screen.

                        // Re-fit the camera whenever the visible bin set changes
                        // (new bin added, filter/search changed) so every plotted
                        // marker actually ends up on screen, not just the ones
                        // near the initial camera target.
                        final fitSignature =
                            (sortedBins.map((b) => b.binId).toList()..sort())
                                .join(',');
                        if (_mapReady && fitSignature != _lastFitSignature) {
                          _lastFitSignature = fitSignature;
                          WidgetsBinding.instance.addPostFrameCallback(
                            (_) => _fitMapToBins(sortedBins),
                          );
                        }

                        final initialCenter = ll.LatLng(
                          _userLat ??
                              (sortedBins.isNotEmpty
                                  ? sortedBins.first.latitude
                                  : 7.7380),
                          _userLng ??
                              (sortedBins.isNotEmpty
                                  ? sortedBins.first.longitude
                                  : 4.4300),
                        );

                        return FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: initialCenter,
                            initialZoom: 16.5,
                            onMapReady: () {
                              _mapReady = true;
                              _lastFitSignature = fitSignature;
                              _fitMapToBins(sortedBins);
                            },
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.example.polyclean',
                            ),
                            if (_userLat != null && _userLng != null)
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: ll.LatLng(_userLat!, _userLng!),
                                    width: 30,
                                    height: 30,
                                    child: const Icon(
                                      Icons.my_location,
                                      size: 24,
                                      color: Colors.blueAccent,
                                    ),
                                  ),
                                ],
                              ),
                            MarkerLayer(
                              markers: sortedBins.map((bin) {
                                final isFull =
                                    bin.fillLevel.toLowerCase() == 'full';
                                return Marker(
                                  point: ll.LatLng(bin.latitude, bin.longitude),
                                  width: 130,
                                  height: 46,
                                  alignment: Alignment.topCenter,
                                  child: GestureDetector(
                                    onTap: () => _openBinDetail(bin),
                                    child: _BinMarkerPill(
                                      name: bin.name,
                                      isFull: isFull,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        );
                      }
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

/// Labelled pill marker: a coloured bin-icon badge next to the bin's name,
/// with a small downward pointer anchored on the exact coordinate.
class _BinMarkerPill extends StatelessWidget {
  final String name;
  final bool isFull;

  const _BinMarkerPill({required this.name, required this.isFull});

  @override
  Widget build(BuildContext context) {
    final Color accent = isFull ? AppColors.danger : AppColors.success;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.only(left: 4, right: 10, top: 4, bottom: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withOpacity(0.30), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.16),
                blurRadius: 3,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: accent,
                child: const Icon(
                  Icons.delete_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        CustomPaint(size: const Size(14, 9), painter: _PointerPainter()),
      ],
    );
  }
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
