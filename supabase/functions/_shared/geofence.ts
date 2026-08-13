/**
 * Ray-casting algorithm to check if a point is inside a polygon.
 * Mirrors: lib/core/utils/geofence_utils.dart
 */
export function isPointInPolygon(
  lat: number,
  lng: number,
  polygon: { latitude: number; longitude: number }[]
): boolean {
  if (polygon.length < 3) return false;
  let inside = false;
  let j = polygon.length - 1;
  for (let i = 0; i < polygon.length; i++) {
    const pi = polygon[i];
    const pj = polygon[j];
    const xi = pi.latitude;
    const yi = pi.longitude;
    const xj = pj.latitude;
    const yj = pj.longitude;
    const intersect = ((yi > lng) !== (yj > lng)) &&
      (lat < ((xj - xi) * (lng - yi)) / (yj - yi) + xi);
    if (intersect) inside = !inside;
    j = i;
  }
  return inside;
}

/**
 * Calculates the shortest distance in meters from a point (lat, lng) to any polygon boundary edge.
 * Mirrors: lib/core/utils/geofence_utils.dart
 */
export function distanceToPolygonEdge(
  lat: number,
  lng: number,
  polygon: { latitude: number; longitude: number }[]
): number {
  if (polygon.length === 0) return Infinity;
  let minDistance = Infinity;
  for (let i = 0; i < polygon.length; i++) {
    const p1 = polygon[i];
    const p2 = polygon[(i + 1) % polygon.length];
    const d = pointToSegmentDistance(lat, lng, p1.latitude, p1.longitude, p2.latitude, p2.longitude);
    if (d < minDistance) {
      minDistance = d;
    }
  }
  return minDistance;
}

function pointToSegmentDistance(
  lat: number,
  lng: number,
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number
): number {
  const l2 = distanceSquared(lat1, lng1, lat2, lng2);
  if (l2 === 0) return haversineDistance(lat, lng, lat1, lng1);

  const t = ((lat - lat1) * (lat2 - lat1) + (lng - lng1) * (lng2 - lng1)) / l2;
  const clampedT = Math.max(0, Math.min(1, t));

  const projLat = lat1 + clampedT * (lat2 - lat1);
  const projLng = lng1 + clampedT * (lng2 - lng1);

  return haversineDistance(lat, lng, projLat, projLng);
}

function distanceSquared(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const dLat = lat2 - lat1;
  const dLng = lng2 - lng1;
  return dLat * dLat + dLng * dLng;
}

function haversineDistance(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const r = 6371000; // Earth radius in meters
  const dLat = rad(lat2 - lat1);
  const dLng = rad(lng2 - lng1);
  const a = Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return r * c;
}

function rad(degree: number): number {
  return (degree * Math.PI) / 180;
}
