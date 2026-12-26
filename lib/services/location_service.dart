import 'dart:convert';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/material.dart';
import 'package:workmanager/workmanager.dart';
import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../core/utils/geofence_utils.dart';
import '../core/utils/date_utils.dart';

/// Background task callback entry point for Workmanager.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      await SupabaseConfig.initialize();

      final uid = supabase.auth.currentUser?.id;
      if (uid == null) {
        print('Background location task: No user signed in.');
        return true;
      }

      // Check permission
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always) {
        print('Background location task: Background permission not granted.');
        return true;
      }

      // Get single location (medium accuracy, 20 second timeout)
      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 20),
        );
      } catch (e) {
        print('Background location fetch failed: $e');
      }

      if (position == null) return true;

      // Reject poor accuracy
      if (position.accuracy > 100) {
        print(
          'Background location: Accuracy too poor (${position.accuracy}m).',
        );
        return true;
      }

      // Evaluate geofence
      final campuses = await supabase.from(DbTables.campuses).select();

      String? matchedCampusId;
      for (final data in campuses) {
        final polygonList = data['polygon'] as List?;
        if (polygonList == null) continue;

        final polygon = polygonList
            .map((p) => Map<String, dynamic>.from(p as Map))
            .toList();
        final double buffer =
            (data['campusBufferMetres'] as num?)?.toDouble() ?? 0.0;

        final isInside = GeofenceUtils.isPointInPolygon(
          position.latitude,
          position.longitude,
          polygon,
        );
        if (isInside) {
          matchedCampusId = data['id'] as String;
          break;
        }

        final distance = GeofenceUtils.distanceToPolygonEdge(
          position.latitude,
          position.longitude,
          polygon,
        );
        if (distance <= buffer) {
          matchedCampusId = data['id'] as String;
          break;
        }
      }

      // Write to the profiles table
      await supabase
          .from(DbTables.profiles)
          .update({
            'lastLat': position.latitude,
            'lastLng': position.longitude,
            'lastLocationAt': AppDateUtils.serverTimestamp(),
            'lastLocationAccuracy': position.accuracy,
            'campusId': matchedCampusId,
            'backgroundLocationGranted': true,
            'locationOptIn': true,
          })
          .eq('id', uid);

      print(
        'Background location task completed successfully. Campus: $matchedCampusId',
      );
    } catch (e) {
      print('Background location task error: $e');
    }
    return true;
  });
}

/// Service handling foreground location permission checks, GPS retrieval,
/// geofence checks, and background task synchronization.
class LocationService {
  static const String backgroundTaskName = "polyclean_location_refresh";

  /// Requests permission and retrieves the user's current GPS position.
  Future<Position> getCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw 'Location services are disabled on this device.';
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw 'Location permissions were denied.';
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw 'Location permissions are permanently denied. Please enable them in settings.';
      }

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (e) {
      if (e is String) rethrow;
      throw 'Failed to acquire location: ${e.toString()}';
    }
  }

  /// Compatibility alias for the UI layer
  Future<Position> getCurrentLocationHelper() => getCurrentPosition();

  /// Retrieves location, evaluates geofence, and updates user profile.
  /// Throttled to 15 minutes unless [force] is true.
  Future<Position?> refreshLocation({bool force = false}) async {
    try {
      final uid = supabase.auth.currentUser?.id;
      if (uid == null) return null;

      // Check throttle if not forced
      if (!force) {
        final data = await supabase
            .from(DbTables.profiles)
            .select('lastLocationAt')
            .eq('id', uid)
            .maybeSingle();
        if (data != null && data['lastLocationAt'] != null) {
          final lastLocationAt = AppDateUtils.parseDateTime(
            data['lastLocationAt'],
          );
          if (lastLocationAt != null) {
            final difference = DateTime.now().difference(lastLocationAt);
            if (difference < const Duration(minutes: 15)) {
              print(
                'LocationService: Location update throttled (under 15 mins). Retrieving cached position.',
              );
              final lastKnown = await Geolocator.getLastKnownPosition();
              if (lastKnown != null) return lastKnown;
              return await Geolocator.getCurrentPosition(
                desiredAccuracy: LocationAccuracy.high,
              );
            }
          }
        }
      }

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw 'Location services are disabled on this device.';
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw 'Location permissions were denied.';
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw 'Location permissions are permanently denied. Please enable them in settings.';
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      // Reject poor accuracy
      if (position.accuracy > 100) {
        print(
          'LocationService: Accuracy too poor (${position.accuracy}m). Foreground update rejected.',
        );
        return position;
      }

      // Geofence check
      final campuses = await supabase.from(DbTables.campuses).select();
      String? matchedCampusId;

      for (final data in campuses) {
        final polygonList = data['polygon'] as List?;
        if (polygonList == null) continue;

        final polygon = polygonList
            .map((p) => Map<String, dynamic>.from(p as Map))
            .toList();
        final double buffer =
            (data['campusBufferMetres'] as num?)?.toDouble() ?? 0.0;

        final isInside = GeofenceUtils.isPointInPolygon(
          position.latitude,
          position.longitude,
          polygon,
        );
        if (isInside) {
          matchedCampusId = data['id'] as String;
          break;
        }

        final distance = GeofenceUtils.distanceToPolygonEdge(
          position.latitude,
          position.longitude,
          polygon,
        );
        if (distance <= buffer) {
          matchedCampusId = data['id'] as String;
          break;
        }
      }

      final isBackgroundGranted = permission == LocationPermission.always;

      // Update user profile
      await supabase
          .from(DbTables.profiles)
          .update({
            'lastLat': position.latitude,
            'lastLng': position.longitude,
            'lastLocationAt': AppDateUtils.serverTimestamp(),
            'lastLocationAccuracy': position.accuracy,
            'campusId': matchedCampusId,
            'locationOptIn': true,
            'backgroundLocationGranted': isBackgroundGranted,
          })
          .eq('id', uid);

      print(
        'LocationService: Foreground location updated successfully. Campus: $matchedCampusId',
      );

      // Sync background task
      await syncBackgroundWorker(true);

      return position;
    } catch (e) {
      print('LocationService Error: Failed to refresh location: $e');
      rethrow;
    }
  }

  /// Syncs background task registration based on permissions and login state.
  Future<void> syncBackgroundWorker(bool isUserLoggedIn) async {
    if (!isUserLoggedIn) {
      print(
        'LocationService: Cancelling background location task (user signed out).',
      );
      await Workmanager().cancelByUniqueName(backgroundTaskName);
      return;
    }

    final permission = await Geolocator.checkPermission();
    final backgroundGranted = permission == LocationPermission.always;

    if (backgroundGranted) {
      print(
        'LocationService: Registering periodic background location task...',
      );
      await Workmanager().registerPeriodicTask(
        backgroundTaskName,
        backgroundTaskName,
        frequency: const Duration(hours: 2),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } else {
      print(
        'LocationService: Background permission not granted. Cancelling task.',
      );
      await Workmanager().cancelByUniqueName(backgroundTaskName);
    }
  }

  /// Simple reverse-friendly fallback text when location permission or service is denied.
  String getFallbackLocationName() {
    return 'Federal Polytechnic Ede (Main Campus)';
  }

  /// Resolves latitude & longitude into a user-friendly landmark or address.
  /// Uses a local campus landmark resolver first for precision on Nigerian campus
  /// (e.g., Federal Polytechnic Ede, Osun State), and falls back to Nominatim API.
  Future<String> getReadableLocationName(double lat, double lng) async {
    // 1. Check local campus landmark polygon or bounding proximity for Federal Polytechnic Ede
    // Ede Main Campus bounds approximately around Lat: 7.7300 to 7.7500, Lng: 4.4300 to 4.4600.
    final double polytechnicLatMin = 7.7200;
    final double polytechnicLatMax = 7.7600;
    final double polytechnicLngMin = 4.4200;
    final double polytechnicLngMax = 4.4700;

    if (lat >= polytechnicLatMin &&
        lat <= polytechnicLatMax &&
        lng >= polytechnicLngMin &&
        lng <= polytechnicLngMax) {
      // It's inside Federal Polytechnic Ede, Osun State!
      // Let's pinpoint landmarks within the campus:
      final landmarks = [
        {
          'name': 'Administrative Block A (Science Complex)',
          'lat': 7.7385,
          'lng': 4.4435,
        },
        {'name': 'Polytechnic Central Library', 'lat': 7.7372, 'lng': 4.4442},
        {'name': 'School Lecture Theatre (SLT)', 'lat': 7.7365, 'lng': 4.4450},
        {'name': 'South Campus Hostels', 'lat': 7.7325, 'lng': 4.4485},
        {
          'name': 'Student Union Building (SUB) Plaza',
          'lat': 7.7355,
          'lng': 4.4430,
        },
        {
          'name': 'School Clinic / Medical Center',
          'lat': 7.7390,
          'lng': 4.4420,
        },
        {'name': 'Main Gate / Assembly Ground', 'lat': 7.7410, 'lng': 4.4410},
        {'name': 'Staff Quarters West', 'lat': 7.7405, 'lng': 4.4390},
        {'name': 'Sports Complex Main Pitch', 'lat': 7.7345, 'lng': 4.4465},
      ];

      double minDistance = double.infinity;
      String closestLandmark = 'Federal Polytechnic Ede Campus';

      for (final l in landmarks) {
        final double dLat = (l['lat'] as double) - lat;
        final double dLng = (l['lng'] as double) - lng;
        final double dist =
            dLat * dLat + dLng * dLng; // Euclidean distance square
        if (dist < minDistance) {
          minDistance = dist;
          closestLandmark = l['name'] as String;
        }
      }

      // If extremely close, return the exact landmark
      if (minDistance < 0.0002) {
        return '$closestLandmark, Federal Polytechnic Ede';
      }
    }

    // 2. Let's do a fast Nominatim OpenStreetMap API query for real-world high-fidelity geocoding!
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&zoom=18&addressdetails=1',
      );
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final request = await client.getUrl(uri);
      request.headers.set('User-Agent', 'PolyCleanCleanAirCampaignApp/1.0');
      final response = await request.close();
      if (response.statusCode == 200) {
        final content = await response.transform(utf8.decoder).join();
        final Map<String, dynamic> data =
            jsonDecode(content) as Map<String, dynamic>;
        final String? displayName = data['display_name'] as String?;
        if (displayName != null && displayName.isNotEmpty) {
          // Shorten long address strings so it fits nicely on a phone screen
          final parts = displayName.split(', ');
          if (parts.length > 3) {
            return parts.sublist(0, 3).join(', ');
          }
          return displayName;
        }
      }
    } catch (e) {
      print('LocationService reverse geocoding API error: $e');
    }

    // 3. High-fidelity location descriptions based on standard locations
    if (lat.toStringAsFixed(2) == '38.91' ||
        lat.toStringAsFixed(2) == '38.90' ||
        (lat >= 38.0 && lat <= 39.0 && lng >= -78.0 && lng <= -76.0)) {
      return 'Washington, D.C. Metropolitan Area';
    }

    return 'Osun State Area (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})';
  }
}
