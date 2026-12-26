import 'dart:math';
import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../core/utils/date_utils.dart';

/// Manages the campus geofence polygons stored in the `campuses` table.
///
/// Both [ReminderService] and the background `callbackDispatcher` iterate every
/// row in this table and match the first polygon that contains the
/// user, so adding a row here is enough to change geofence behaviour
/// app-wide — no changes to the evaluation logic are needed.
class CampusService {
  /// Row id of the real Federal Polytechnic Ede campus.
  static const String edeCampusId = 'ede_main_campus';

  /// Row id of the temporary, developer-only testing geofence.
  /// See the "TEST GEOFENCE" section below.
  static const String testCampusId = 'test_location';

  /// Canonical Ede polygon — the same values [AdminBootstrapService] seeds
  /// with. Kept here so [useEdeCampus] can restore the row if it is ever
  /// missing, rather than depending on the bootstrap's "only when empty" rule.
  static const List<Map<String, double>> edeDefaultPolygon = [
    {'latitude': 7.747, 'longitude': 4.431},
    {'latitude': 7.747, 'longitude': 4.451},
    {'latitude': 7.727, 'longitude': 4.451},
    {'latitude': 7.727, 'longitude': 4.431},
  ];

  /// Streams every configured campus, newest state first. Each entry carries
  /// its row `id` alongside the stored fields.
  Stream<List<Map<String, dynamic>>> streamCampuses() {
    return supabase.from(DbTables.campuses).stream(primaryKey: ['id']).map((
      rows,
    ) {
      return rows.map((row) => {'id': row['id'], ...row}).toList();
    });
  }

  /// One-shot read of every configured campus.
  Future<List<Map<String, dynamic>>> getCampuses() async {
    final rows = await supabase.from(DbTables.campuses).select();
    return rows.map((row) => {'id': row['id'], ...row}).toList();
  }

  // ---------------------------------------------------------------------------
  // TEST GEOFENCE — developer-only. Everything below (plus the matching block
  // in admin_debug_screen.dart) can be deleted in one pass once testing is
  // finished; nothing else in the app depends on it, and the real Ede row
  // is never modified by any of it.
  // ---------------------------------------------------------------------------

  /// Points the geofence at [latitude]/[longitude] by adding a small square
  /// campus centred there. The Ede row is left completely untouched, so
  /// this is fully reversible via [useEdeCampus].
  Future<void> useTestLocation(
    double latitude,
    double longitude, {
    double halfSideMetres = 200,
  }) async {
    // Convert metres to degrees. Latitude is ~111.32 km/deg everywhere;
    // longitude shrinks by cos(latitude) as you move away from the equator.
    const double metresPerDegreeLat = 111320;
    final double latDelta = halfSideMetres / metresPerDegreeLat;
    final double lngDelta =
        halfSideMetres /
        (metresPerDegreeLat *
            cos(latitude * pi / 180).abs().clamp(0.000001, 1.0));

    await supabase.from(DbTables.campuses).upsert({
      'id': testCampusId,
      'name': 'Test Location (Temporary)',
      'campusBufferMetres': 100.0,
      'isTest': true,
      'polygon': [
        {'latitude': latitude + latDelta, 'longitude': longitude - lngDelta},
        {'latitude': latitude + latDelta, 'longitude': longitude + lngDelta},
        {'latitude': latitude - latDelta, 'longitude': longitude + lngDelta},
        {'latitude': latitude - latDelta, 'longitude': longitude - lngDelta},
      ],
      'centreLat': latitude,
      'centreLng': longitude,
      'createdAt': AppDateUtils.serverTimestamp(),
    });
  }

  /// Switches back to the real campus: removes the temporary test geofence and,
  /// as a safety net, recreates the Ede row if it has gone missing.
  Future<void> useEdeCampus() async {
    await supabase.from(DbTables.campuses).delete().eq('id', testCampusId);

    final edeDoc = await supabase
        .from(DbTables.campuses)
        .select()
        .eq('id', edeCampusId)
        .maybeSingle();
    if (edeDoc == null) {
      await supabase.from(DbTables.campuses).insert({
        'id': edeCampusId,
        'name': 'Federal Polytechnic Ede (Main Campus)',
        'campusBufferMetres': 100.0,
        'polygon': edeDefaultPolygon,
        'createdAt': AppDateUtils.serverTimestamp(),
      });
    }
  }

  /// Whether the temporary test geofence is currently active.
  Future<bool> isTestLocationActive() async {
    final doc = await supabase
        .from(DbTables.campuses)
        .select('id')
        .eq('id', testCampusId)
        .maybeSingle();
    return doc != null;
  }
}
