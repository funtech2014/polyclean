import '../../core/utils/date_utils.dart';

/// Model representing a physical waste collection bin on campus.
class BinModel {
  final String binId;
  final String name;
  final String locationName;
  final double latitude;
  final double longitude;
  final String zone;
  final String capacity;
  final String fillLevel;
  final String status;
  final DateTime? lastEmptiedAt;
  final String createdBy;
  final DateTime createdAt;

  BinModel({
    required this.binId,
    required this.name,
    required this.locationName,
    required this.latitude,
    required this.longitude,
    required this.zone,
    required this.capacity,
    required this.fillLevel,
    required this.status,
    this.lastEmptiedAt,
    required this.createdBy,
    required this.createdAt,
  });

  /// Factory constructor to create a BinModel from a Firestore map.
  factory BinModel.fromMap(Map<String, dynamic> map, String id) {
    return BinModel(
      binId: id,
      name: map['name'] ?? '',
      locationName: map['locationName'] ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      zone: map['zone'] ?? '',
      capacity: map['capacity'] ?? 'medium',
      fillLevel: map['fillLevel'] ?? 'empty',
      status: map['status'] ?? 'active',
      lastEmptiedAt: AppDateUtils.parseDateTime(map['lastEmptiedAt']),
      createdBy: map['createdBy'] ?? '',
      createdAt: AppDateUtils.parseDateTime(map['createdAt']) ?? DateTime.now(),
    );
  }

  /// Converts the BinModel instance to a map for Firestore.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'locationName': locationName,
      'latitude': latitude,
      'longitude': longitude,
      'zone': zone,
      'capacity': capacity,
      'fillLevel': fillLevel,
      'status': status,
      'lastEmptiedAt': lastEmptiedAt != null
          ? AppDateUtils.toTimestamp(lastEmptiedAt)
          : null,
      'createdBy': createdBy,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
    };
  }

  /// Creates a copy of the BinModel with replaced fields.
  BinModel copyWith({
    String? binId,
    String? name,
    String? locationName,
    double? latitude,
    double? longitude,
    String? zone,
    String? capacity,
    String? fillLevel,
    String? status,
    DateTime? lastEmptiedAt,
    String? createdBy,
    DateTime? createdAt,
  }) {
    return BinModel(
      binId: binId ?? this.binId,
      name: name ?? this.name,
      locationName: locationName ?? this.locationName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      zone: zone ?? this.zone,
      capacity: capacity ?? this.capacity,
      fillLevel: fillLevel ?? this.fillLevel,
      status: status ?? this.status,
      lastEmptiedAt: lastEmptiedAt ?? this.lastEmptiedAt,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
