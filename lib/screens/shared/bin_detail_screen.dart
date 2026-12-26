import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/auth_provider.dart';
import '../../providers/bin_provider.dart';
import '../../providers/report_provider.dart';
import '../../providers/notification_provider.dart';
import '../../models/bin_model.dart';
import '../../models/report_model.dart';
import '../../models/notification_model.dart';
import '../../services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';

/// Hub for everything specific to one bin: live Empty/Full status, a map
/// showing a line from the user's current location to the bin, a
/// "report as full" action (dialog, photo required as proof, resubmittable
/// any time), and the activity feed of every report tied to this bin.
/// Shared by both roles — admins get the Empty/Full toggle instead of the
/// report action, since flipping a bin's status is an admin-only concern.
class BinDetailScreen extends StatefulWidget {
  final String binId;

  const BinDetailScreen({super.key, required this.binId});

  @override
  State<BinDetailScreen> createState() => _BinDetailScreenState();
}

class _BinDetailScreenState extends State<BinDetailScreen> {
  Position? _userPosition;
  final MapController _mapController = MapController();

  // Created once and reused across every build() — creating these inline in
  // build() would open a brand-new realtime listener (and, for the bin
  // stream, a brand-new map platform view) on every rebuild, e.g. the
  // moment _loadUserLocation() resolves and calls setState().
  late final Stream<BinModel> _binStream;
  late final Stream<List<ReportModel>> _reportsStream;

  @override
  void initState() {
    super.initState();
    _binStream = Provider.of<BinProvider>(
      context,
      listen: false,
    ).streamSingleBin(widget.binId);
    _reportsStream = Provider.of<ReportProvider>(
      context,
      listen: false,
    ).streamReportsByBin(widget.binId);
    _loadUserLocation();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadUserLocation() async {
    try {
      final pos = await LocationService().getCurrentLocationHelper();
      if (mounted) {
        setState(() => _userPosition = pos);
        _fitMapToRoute();
      }
    } catch (_) {
      // Silently ignore — the map still shows the bin on its own.
    }
  }

  void _fitMapToRoute() {
    final pos = _userPosition;
    if (pos == null || _lastBin == null) return;
    final bin = _lastBin!;

    final bounds = LatLngBounds(
      ll.LatLng(
        pos.latitude < bin.latitude ? pos.latitude : bin.latitude,
        pos.longitude < bin.longitude ? pos.longitude : bin.longitude,
      ),
      ll.LatLng(
        pos.latitude > bin.latitude ? pos.latitude : bin.latitude,
        pos.longitude > bin.longitude ? pos.longitude : bin.longitude,
      ),
    );
    _mapController.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(72)),
    );
  }

  BinModel? _lastBin;

  /// Opens a self-contained "report this bin as full" alert dialog. Each
  /// call starts with fresh local state (note/photo), so a user can submit
  /// a report for the same bin as many times as they like — nothing here
  /// is disabled after a successful submission.
  void _showReportDialog(BinModel bin) {
    final noteController = TextEditingController();
    File? proofImage;
    bool isSubmitting = false;
    // Surfaced inside the dialog itself — a SnackBar here would render at the
    // bottom of the page, behind the modal barrier, where it reads as an error
    // "under" the dialog.
    String? dialogError;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> pickImage(ImageSource source) async {
              try {
                final picker = ImagePicker();
                final picked = await picker.pickImage(
                  source: source,
                  imageQuality: 60,
                  maxWidth: 1280,
                );
                if (picked != null) {
                  setDialogState(() {
                    proofImage = File(picked.path);
                    dialogError = null;
                  });
                }
              } catch (e) {
                setDialogState(() => dialogError = 'Failed to pick image: $e');
              }
            }

            void showImageSourceSheet() {
              showModalBottomSheet(
                context: dialogContext,
                builder: (sheetContext) {
                  return SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            'SELECT PROOF PHOTO',
                            style: AppTextStyles.eyebrow,
                          ),
                        ),
                        ListTile(
                          leading: const Icon(
                            Icons.camera_alt_outlined,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            'Take Photo',
                            style: AppTextStyles.bodyLarge,
                          ),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            pickImage(ImageSource.camera);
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
                            Navigator.pop(sheetContext);
                            pickImage(ImageSource.gallery);
                          },
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  );
                },
              );
            }

            Future<void> submit() async {
              final user = Provider.of<AuthProvider>(
                context,
                listen: false,
              ).currentUser;
              if (user == null) return;

              if (proofImage == null) {
                setDialogState(
                  () => dialogError =
                      'Please attach a photo as proof before submitting.',
                );
                return;
              }

              setDialogState(() {
                dialogError = null;
                isSubmitting = true;
              });

              final reportProvider = Provider.of<ReportProvider>(
                context,
                listen: false,
              );
              final notificationProvider = Provider.of<NotificationProvider>(
                context,
                listen: false,
              );
              final reportId = const Uuid().v4();

              final report = ReportModel(
                reportId: reportId,
                userId: user.uid,
                reporterName: user.fullName,
                reporterPhone: user.phone,
                reporterPhotoUrl: user.photoUrl,
                title: 'Bin Full Report: ${bin.name}',
                description: noteController.text.trim().isNotEmpty
                    ? noteController.text.trim()
                    : 'Reported this bin as full.',
                locationName: bin.locationName,
                latitude: bin.latitude,
                longitude: bin.longitude,
                binId: bin.binId,
                status: 'pending',
                priority: 'high',
                reportType: 'bin_full',
                createdAt: DateTime.now(),
              );

              try {
                await reportProvider.createReport(report, proofImage);
                await notificationProvider.notifyAdmins(
                  NotificationModel(
                    notificationId: '',
                    title: 'Bin Reported Full',
                    body:
                        '${user.fullName} reported "${bin.name}" (${bin.zone}) as full and awaiting collection.',
                    type: 'status_update',
                    relatedReportId: reportId,
                    createdAt: DateTime.now(),
                  ),
                );
                if (mounted) {
                  Navigator.of(dialogContext).pop();
                  AppSnackbar.showSuccess(
                    context,
                    'Report submitted — admin has been notified.',
                  );
                }
              } catch (e) {
                if (dialogContext.mounted) {
                  setDialogState(() {
                    dialogError = 'Failed to submit report: $e';
                    isSubmitting = false;
                  });
                }
              }
            }

            return AlertDialog(
              title: Text('Report This Bin', style: AppTextStyles.h3),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppTextField(
                      label: 'Additional details (optional)',
                      hintText: 'e.g., overflowing near the SLT entrance',
                      controller: noteController,
                      maxLines: 2,
                      prefixIcon: Icons.notes,
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: showImageSourceSheet,
                      child: Container(
                        width: double.infinity,
                        height: 120,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.inputRadius,
                          ),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: proofImage == null
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.add_a_photo_outlined,
                                    color: AppColors.muted,
                                    size: 28,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Attach proof photo (required)',
                                    style: AppTextStyles.bodyMediumMuted,
                                  ),
                                ],
                              )
                            : Stack(
                                fit: StackFit.expand,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.inputRadius,
                                    ),
                                    child: Image.file(
                                      proofImage!,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: GestureDetector(
                                      onTap: () => setDialogState(
                                        () => proofImage = null,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    if (dialogError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.inputRadius,
                          ),
                          border: Border.all(
                            color: AppColors.danger.withOpacity(0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.danger,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Cancel',
                    style: AppTextStyles.bodyMediumMuted.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSubmitting ? null : submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.buttonRadius,
                      ),
                    ),
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Submit Report',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    ).then((_) => noteController.dispose());
  }

  Future<void> _setFillLevel(BinModel bin, String level) async {
    final binProvider = Provider.of<BinProvider>(context, listen: false);
    try {
      await binProvider.updateFillLevel(bin.binId, level);
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Bin marked as ${level == 'full' ? 'Full' : 'Empty'}.',
        );
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Failed to update bin: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = Provider.of<AuthProvider>(context, listen: false).isAdmin;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Bin Details', style: AppTextStyles.h3)),
      body: StreamBuilder<BinModel>(
        stream: _binStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return EmptyState(
              icon: Icons.error_outline_rounded,
              headline: 'Bin not found',
              description: 'This bin may have been removed.',
              actionText: 'Back',
              onActionTap: () => Navigator.pop(context),
            );
          }

          final bin = snapshot.data!;
          _lastBin = bin;
          final isFull = bin.fillLevel.toLowerCase() == 'full';
          final distanceKm = _userPosition != null
              ? Geolocator.distanceBetween(
                      _userPosition!.latitude,
                      _userPosition!.longitude,
                      bin.latitude,
                      bin.longitude,
                    ) /
                    1000
              : null;

          return StreamBuilder<List<ReportModel>>(
            stream: _reportsStream,
            builder: (context, reportSnapshot) {
              final reports = reportSnapshot.data ?? [];

              return SingleChildScrollView(
                padding: const EdgeInsets.all(
                  AppSpacing.screenHorizontalPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Header
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(bin.name, style: AppTextStyles.h2),
                              const SizedBox(height: 4),
                              Text(
                                '${bin.zone} · ${bin.capacity}',
                                style: AppTextStyles.bodyMediumMuted,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                bin.locationName,
                                style: AppTextStyles.bodyMediumMuted,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.getFillLevelSurfaceColor(
                              bin.fillLevel,
                            ),
                            borderRadius: BorderRadius.circular(
                              AppSpacing.chipRadius,
                            ),
                            border: Border.all(
                              color: AppColors.getFillLevelColor(
                                bin.fillLevel,
                              ).withOpacity(0.3),
                            ),
                          ),
                          child: Text(
                            isFull ? 'FULL' : 'EMPTY',
                            style: AppTextStyles.eyebrow.copyWith(
                              color: AppColors.getFillLevelColor(bin.fillLevel),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 2. Admin-only Empty/Full control
                    if (isAdmin) ...[
                      Text('ADMIN CONTROL', style: AppTextStyles.eyebrow),
                      const SizedBox(height: 8),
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
                        selected: {isFull ? 'full' : 'empty'},
                        onSelectionChanged: (selection) =>
                            _setFillLevel(bin, selection.first),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // 3. Map with route line to the bin
                    Text('DIRECTIONS', style: AppTextStyles.eyebrow),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.cardRadius,
                      ),
                      child: SizedBox(
                        height: 220,
                        child: FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: ll.LatLng(
                              bin.latitude,
                              bin.longitude,
                            ),
                            initialZoom: 16,
                            onMapReady: _fitMapToRoute,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.example.polyclean',
                            ),
                            if (_userPosition != null)
                              PolylineLayer(
                                polylines: [
                                  Polyline(
                                    points: [
                                      ll.LatLng(
                                        _userPosition!.latitude,
                                        _userPosition!.longitude,
                                      ),
                                      ll.LatLng(bin.latitude, bin.longitude),
                                    ],
                                    color: AppColors.primary,
                                    strokeWidth: 4,
                                  ),
                                ],
                              ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: ll.LatLng(bin.latitude, bin.longitude),
                                  width: 40,
                                  height: 40,
                                  child: Icon(
                                    Icons.location_pin,
                                    size: 40,
                                    color: isFull
                                        ? AppColors.danger
                                        : AppColors.success,
                                  ),
                                ),
                                if (_userPosition != null)
                                  Marker(
                                    point: ll.LatLng(
                                      _userPosition!.latitude,
                                      _userPosition!.longitude,
                                    ),
                                    width: 32,
                                    height: 32,
                                    child: const Icon(
                                      Icons.my_location,
                                      size: 26,
                                      color: Colors.blueAccent,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (distanceKm != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.social_distance_outlined,
                            size: 16,
                            color: AppColors.muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${distanceKm.toStringAsFixed(2)} km from your current location',
                            style: AppTextStyles.bodyMediumMuted,
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 24),

                    // 4. Report-as-full action — users only, admins act via the
                    // Admin Control toggle above instead. Once the bin is
                    // confirmed Full, reporting closes until admin empties it.
                    if (!isAdmin) ...[
                      Text('REPORT THIS BIN', style: AppTextStyles.eyebrow),
                      const SizedBox(height: 8),
                      if (isFull)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.cardRadius,
                            ),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_outline,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'This bin has already been reported as full. Reporting reopens once admin empties it.',
                                  style: AppTextStyles.bodyMediumMuted,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        SecondaryButton(
                          text: 'Report Bin as Full',
                          icon: Icons.report_outlined,
                          onPressed: () => _showReportDialog(bin),
                        ),
                      const SizedBox(height: 24),
                    ],

                    // 5. Activity feed
                    SectionHeader(title: 'Activity on This Bin'),
                    const SizedBox(height: 8),
                    if (reportSnapshot.connectionState ==
                        ConnectionState.waiting)
                      const LoadingSkeleton(count: 2, height: 84)
                    else if (reports.isEmpty)
                      const EmptyState(
                        icon: Icons.forum_outlined,
                        headline: 'No activity yet',
                        description:
                            'Reports and updates about this bin will appear here.',
                        compact: true,
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: reports.length,
                        itemBuilder: (context, index) {
                          final r = reports[index];
                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.cardVerticalGap,
                            ),
                            child: AppCard(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AppAvatar(
                                    photoUrl: r.reporterPhotoUrl,
                                    fullName: r.reporterName,
                                    radius: 16,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          r.reporterName,
                                          style: AppTextStyles.bodyLarge
                                              .copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          r.title,
                                          style: AppTextStyles.bodyMedium
                                              .copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          r.description,
                                          style: AppTextStyles.bodyMediumMuted,
                                        ),
                                        if (r.imageUrl != null &&
                                            r.imageUrl!.trim().isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            child: Image.network(
                                              r.imageUrl!,
                                              height: 90,
                                              width: double.infinity,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  Container(
                                                    height: 90,
                                                    color: AppColors.border,
                                                    child: const Icon(
                                                      Icons
                                                          .broken_image_outlined,
                                                      color: AppColors.muted,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 8),
                                        Text(
                                          DateFormat(
                                            'MMM dd, yyyy · hh:mm a',
                                          ).format(r.createdAt),
                                          style: AppTextStyles.bodyMediumMuted
                                              .copyWith(
                                                fontSize: AppColors.sizeEyebrow,
                                              ),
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
                    const SizedBox(height: 24),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
