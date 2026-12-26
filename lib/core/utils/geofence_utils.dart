import 'dart:math';

/// Utility methods for geographic computations, specifically polygon geofencing.
class GeofenceUtils {
  /// Ray-casting algorithm to check if a point is inside a polygon.
  /// Each vertex in the polygon is a map with 'latitude' and 'longitude' keys.
  static bool isPointInPolygon(
    double lat,
    double lng,
    List<Map<String, dynamic>> polygon,
  ) {
    if (polygon.length < 3) return false;
    bool inside = false;
    int j = polygon.length - 1;
    for (int i = 0; i < polygon.length; i++) {
      final pi = polygon[i];
      final pj = polygon[j];
      final double xi = (pi['latitude'] as num).toDouble();
      final double yi = (pi['longitude'] as num).toDouble();
      final double xj = (pj['latitude'] as num).toDouble();
      final double yj = (pj['longitude'] as num).toDouble();
      final intersect =
          ((yi > lng) != (yj > lng)) &&
          (lat < (xj - xi) * (lng - yi) / (yj - yi) + xi);
      if (intersect) inside = !inside;
      j = i;
    }
    return inside;
  }

  /// Calculates the shortest distance in meters from a point (lat, lng) to any polygon boundary edge.
  static double distanceToPolygonEdge(
    double lat,
    double lng,
    List<Map<String, dynamic>> polygon,
  ) {
    if (polygon.isEmpty) return double.infinity;
    double minDistance = double.infinity;
    for (int i = 0; i < polygon.length; i++) {
      final p1 = polygon[i];
      final p2 = polygon[(i + 1) % polygon.length];
      final d = _pointToSegmentDistance(
        lat,
        lng,
        (p1['latitude'] as num).toDouble(),
        (p1['longitude'] as num).toDouble(),
        (p2['latitude'] as num).toDouble(),
        (p2['longitude'] as num).toDouble(),
      );
      if (d < minDistance) {
        minDistance = d;
      }
    }
    return minDistance;
  }

  /// Shortest distance from point (lat, lng) to segment (lat1, lng1) -> (lat2, lng2) in meters.
  static double _pointToSegmentDistance(
    double lat,
    double lng,
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final double l2 = _distanceSquared(lat1, lng1, lat2, lng2);
    if (l2 == 0) return _haversineDistance(lat, lng, lat1, lng1);

    // Projection factor t (clamped to [0, 1])
    final double t =
        ((lat - lat1) * (lat2 - lat1) + (lng - lng1) * (lng2 - lng1)) / l2;
    final double clampedT = t < 0 ? 0 : (t > 1 ? 1 : t);

    // Nearest point coordinates on the segment
    final double projLat = lat1 + clampedT * (lat2 - lat1);
    final double projLng = lng1 + clampedT * (lng2 - lng1);

    return _haversineDistance(lat, lng, projLat, projLng);
  }

  /// Great-circle distance between two coordinates, in metres. Pure maths —
  /// no plugin or permission needed, so services can use it freely.
  static double distanceBetweenMetres(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) => _haversineDistance(lat1, lng1, lat2, lng2);

  static double _distanceSquared(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final double dLat = lat2 - lat1;
    final double dLng = lng2 - lng1;
    return dLat * dLat + dLng * dLng;
  }

  static double _haversineDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double r = 6371000; // Earth's radius in meters
    final double dLat = _rad(lat2 - lat1);
    final double dLng = _rad(lng2 - lng1);
    final double a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_rad(lat1)) * cos(_rad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  static double _rad(double degree) => degree * pi / 180;
}
