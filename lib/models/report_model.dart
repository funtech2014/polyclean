import '../../core/utils/date_utils.dart';

/// Model representing a reported waste issue.
class ReportModel {
  final String reportId;
  final String userId;
  final String reporterName;
  final String reporterPhone;
  final String? reporterPhotoUrl;
  final String title;
  final String description;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;
  final String locationName;
  final String? binId;
  final String status;
  final String priority;
  final String? assignedTo;
  final String? adminNote;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? resolvedAt;
  final String reportType;

  ReportModel({
    required this.reportId,
    required this.userId,
    required this.reporterName,
    required this.reporterPhone,
    this.reporterPhotoUrl,
    required this.title,
    required this.description,
    this.imageUrl,
    this.latitude,
    this.longitude,
    required this.locationName,
    this.binId,
    required this.status,
    required this.priority,
    this.assignedTo,
    this.adminNote,
    required this.createdAt,
    this.updatedAt,
    this.resolvedAt,
    this.reportType = 'litter',
  });

  /// Factory constructor to create a ReportModel from a Firestore map.
  factory ReportModel.fromMap(Map<String, dynamic> map, String id) {
    return ReportModel(
      reportId: id,
      userId: map['userId'] ?? '',
      reporterName: map['reporterName'] ?? '',
      reporterPhone: map['reporterPhone'] ?? '',
      reporterPhotoUrl: map['reporterPhotoUrl'],
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      imageUrl: map['imageUrl'],
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      locationName: map['locationName'] ?? '',
      binId: map['binId'],
      status: map['status'] ?? 'pending',
      priority: map['priority'] ?? 'low',
      assignedTo: map['assignedTo'],
      adminNote: map['adminNote'],
      createdAt: AppDateUtils.parseDateTime(map['createdAt']) ?? DateTime.now(),
      updatedAt: AppDateUtils.parseDateTime(map['updatedAt']),
      resolvedAt: AppDateUtils.parseDateTime(map['resolvedAt']),
      reportType: map['reportType'] ?? 'litter',
    );
  }

  /// Converts the ReportModel instance to a map for Firestore.
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'reporterName': reporterName,
      'reporterPhone': reporterPhone,
      'reporterPhotoUrl': reporterPhotoUrl,
      'title': title,
      'description': description,
      'imageUrl': imageUrl,
      'latitude': latitude,
      'longitude': longitude,
      'locationName': locationName,
      'binId': binId,
      'status': status,
      'priority': priority,
      'assignedTo': assignedTo,
      'adminNote': adminNote,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
      'updatedAt': updatedAt != null
          ? AppDateUtils.toTimestamp(updatedAt)
          : null,
      'resolvedAt': resolvedAt != null
          ? AppDateUtils.toTimestamp(resolvedAt)
          : null,
      'reportType': reportType,
    };
  }

  /// Creates a copy of the ReportModel with replaced fields.
  ReportModel copyWith({
    String? reportId,
    String? userId,
    String? reporterName,
    String? reporterPhone,
    String? reporterPhotoUrl,
    String? title,
    String? description,
    String? imageUrl,
    double? latitude,
    double? longitude,
    String? locationName,
    String? binId,
    String? status,
    String? priority,
    String? assignedTo,
    String? adminNote,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? resolvedAt,
    String? reportType,
  }) {
    return ReportModel(
      reportId: reportId ?? this.reportId,
      userId: userId ?? this.userId,
      reporterName: reporterName ?? this.reporterName,
      reporterPhone: reporterPhone ?? this.reporterPhone,
      reporterPhotoUrl: reporterPhotoUrl ?? this.reporterPhotoUrl,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationName: locationName ?? this.locationName,
      binId: binId ?? this.binId,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      assignedTo: assignedTo ?? this.assignedTo,
      adminNote: adminNote ?? this.adminNote,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      reportType: reportType ?? this.reportType,
    );
  }
}
