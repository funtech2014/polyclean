import '../../core/utils/date_utils.dart';

/// Model representing a notification alert sent to users.
class NotificationModel {
  final String notificationId;
  final String title;
  final String body;
  final String type; // 'announcement', 'status_update', 'schedule'
  final String? relatedReportId;
  final bool isRead;
  final DateTime createdAt;
  final bool skipPush;

  NotificationModel({
    required this.notificationId,
    required this.title,
    required this.body,
    required this.type,
    this.relatedReportId,
    this.isRead = false,
    required this.createdAt,
    this.skipPush = false,
  });

  /// Factory constructor to create a NotificationModel from a Firestore map.
  factory NotificationModel.fromMap(Map<String, dynamic> map, String id) {
    return NotificationModel(
      notificationId: id,
      title: map['title'] ?? '',
      body: map['body'] ?? '',
      type: map['type'] ?? 'announcement',
      relatedReportId: map['relatedReportId'],
      isRead: map['isRead'] ?? false,
      createdAt: AppDateUtils.parseDateTime(map['createdAt']) ?? DateTime.now(),
      skipPush: map['skipPush'] ?? false,
    );
  }

  /// Converts the NotificationModel instance to a map for Firestore.
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'body': body,
      'type': type,
      'relatedReportId': relatedReportId,
      'isRead': isRead,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
      'skipPush': skipPush,
    };
  }

  /// Creates a copy of the NotificationModel with replaced fields.
  NotificationModel copyWith({
    String? notificationId,
    String? title,
    String? body,
    String? type,
    String? relatedReportId,
    bool? isRead,
    DateTime? createdAt,
    bool? skipPush,
  }) {
    return NotificationModel(
      notificationId: notificationId ?? this.notificationId,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      relatedReportId: relatedReportId ?? this.relatedReportId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      skipPush: skipPush ?? this.skipPush,
    );
  }
}
