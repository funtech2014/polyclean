import '../../core/utils/date_utils.dart';

/// Model representing a collection schedule for a specific campus zone.
class ScheduleModel {
  final String scheduleId;
  final String zone;
  final int dayOfWeek; // 1 = Monday, 7 = Sunday
  final String timeLabel; // e.g. "08:00 AM"
  final String team;
  final String? note;
  final bool isActive;
  final String createdBy;
  final DateTime createdAt;

  ScheduleModel({
    required this.scheduleId,
    required this.zone,
    int? dayOfWeek,
    String? weekday,
    String? timeLabel,
    String? timeSlot,
    String? team,
    this.note,
    this.isActive = true,
    required this.createdBy,
    required this.createdAt,
  }) : dayOfWeek = dayOfWeek ?? _mapWeekdayToId(weekday),
       timeLabel = timeLabel ?? timeSlot ?? '',
       team = team ?? 'Green Crew';

  // Helper to map weekday string to ID (1-7)
  static int _mapWeekdayToId(String? day) {
    if (day == null) return 1;
    switch (day.trim().toLowerCase()) {
      case 'monday':
        return 1;
      case 'tuesday':
        return 2;
      case 'wednesday':
        return 3;
      case 'thursday':
        return 4;
      case 'friday':
        return 5;
      case 'saturday':
        return 6;
      case 'sunday':
        return 7;
      default:
        return 1;
    }
  }

  // Getters for frontend UI compatibility
  String get weekday {
    switch (dayOfWeek) {
      case 1:
        return 'Monday';
      case 2:
        return 'Tuesday';
      case 3:
        return 'Wednesday';
      case 4:
        return 'Thursday';
      case 5:
        return 'Friday';
      case 6:
        return 'Saturday';
      case 7:
        return 'Sunday';
      default:
        return 'Monday';
    }
  }

  String get timeSlot => timeLabel;

  /// Factory constructor to create a ScheduleModel from a Firestore map.
  factory ScheduleModel.fromMap(Map<String, dynamic> map, String id) {
    return ScheduleModel(
      scheduleId: id,
      zone: map['zone'] ?? '',
      dayOfWeek: map['dayOfWeek'] ?? 1,
      timeLabel: map['timeLabel'] ?? '',
      team: map['team'] ?? '',
      note: map['note'],
      isActive: map['isActive'] ?? true,
      createdBy: map['createdBy'] ?? '',
      createdAt: AppDateUtils.parseDateTime(map['createdAt']) ?? DateTime.now(),
    );
  }

  /// Converts the ScheduleModel instance to a map for Firestore.
  Map<String, dynamic> toMap() {
    return {
      'zone': zone,
      'dayOfWeek': dayOfWeek,
      'timeLabel': timeLabel,
      'team': team,
      'note': note,
      'isActive': isActive,
      'createdBy': createdBy,
      'createdAt': AppDateUtils.toTimestamp(createdAt),
    };
  }

  /// Creates a copy of the ScheduleModel with replaced fields.
  ScheduleModel copyWith({
    String? scheduleId,
    String? zone,
    int? dayOfWeek,
    String? timeLabel,
    String? team,
    String? note,
    bool? isActive,
    String? createdBy,
    DateTime? createdAt,
  }) {
    return ScheduleModel(
      scheduleId: scheduleId ?? this.scheduleId,
      zone: zone ?? this.zone,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      timeLabel: timeLabel ?? this.timeLabel,
      team: team ?? this.team,
      note: note ?? this.note,
      isActive: isActive ?? this.isActive,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
