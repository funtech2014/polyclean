import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../models/schedule_model.dart';

/// Pure service managing waste collection team schedules.
class ScheduleService {
  /// Streams all collection schedules.
  Stream<List<ScheduleModel>> streamSchedules() {
    return supabase.from(DbTables.schedules).stream(primaryKey: ['id']).map((
      rows,
    ) {
      return rows
          .map((row) => ScheduleModel.fromMap(row, row['id'] as String))
          .toList();
    });
  }

  /// Streams active collection schedules specifically for a campus zone.
  Stream<List<ScheduleModel>> streamSchedulesForZone(String zone) {
    return supabase
        .from(DbTables.schedules)
        .stream(primaryKey: ['id'])
        .eq('zone', zone)
        .map((rows) {
          return rows
              .map((row) => ScheduleModel.fromMap(row, row['id'] as String))
              .toList();
        });
  }

  /// Adds a new collection schedule.
  Future<void> addSchedule(ScheduleModel schedule) async {
    try {
      await supabase.from(DbTables.schedules).insert({
        'id': schedule.scheduleId,
        ...schedule.toMap(),
      });
    } catch (e) {
      throw 'Failed to add schedule: ${e.toString()}';
    }
  }

  /// Updates an existing collection schedule.
  Future<void> updateSchedule(ScheduleModel schedule) async {
    try {
      await supabase
          .from(DbTables.schedules)
          .update(schedule.toMap())
          .eq('id', schedule.scheduleId);
    } catch (e) {
      throw 'Failed to update schedule: ${e.toString()}';
    }
  }

  /// Enables or disables a schedule.
  Future<void> toggleActive(String scheduleId, bool isActive) async {
    try {
      await supabase
          .from(DbTables.schedules)
          .update({'isActive': isActive})
          .eq('id', scheduleId);
    } catch (e) {
      throw 'Failed to toggle schedule activity: ${e.toString()}';
    }
  }

  /// Deletes a schedule from the database.
  Future<void> deleteSchedule(String scheduleId) async {
    try {
      await supabase.from(DbTables.schedules).delete().eq('id', scheduleId);
    } catch (e) {
      throw 'Failed to delete schedule: ${e.toString()}';
    }
  }

  /// Works out the next upcoming slot from today's weekday.
  /// Filters active slots, sorts chronologically starting from today, and parses time.
  ScheduleModel? nextCollection(List<ScheduleModel> schedules) {
    final activeSchedules = schedules.where((s) => s.isActive).toList();
    if (activeSchedules.isEmpty) return null;

    final now = DateTime.now();
    final today = now.weekday; // 1 = Monday, 7 = Sunday
    final nowMinutes = now.hour * 60 + now.minute;

    // Sort active schedules so the closest day from today onwards is first.
    activeSchedules.sort((a, b) {
      final minutesA = _parseTimeLabel(a.timeLabel);
      final minutesB = _parseTimeLabel(b.timeLabel);

      int diffA = (a.dayOfWeek - today + 7) % 7;
      int diffB = (b.dayOfWeek - today + 7) % 7;

      // If scheduled for today, but the start time has already passed,
      // it means the next occurrence is next week (7 days from now).
      if (diffA == 0 && nowMinutes > minutesA) {
        diffA = 7;
      }
      if (diffB == 0 && nowMinutes > minutesB) {
        diffB = 7;
      }

      if (diffA != diffB) {
        return diffA.compareTo(diffB);
      }

      // If they are on the same day, sort by the daily minutes
      return minutesA.compareTo(minutesB);
    });

    return activeSchedules.first;
  }

  /// Helper to convert "08:30 AM" or "14:15" style times into total minutes from midnight for sorting.
  int _parseTimeLabel(String label) {
    try {
      final clean = label.trim().toUpperCase();
      final parts = clean.split(' ');
      final timeParts = parts[0].split(':');
      int hour = int.parse(timeParts[0]);
      final int minute = timeParts.length > 1 ? int.parse(timeParts[1]) : 0;

      if (parts.length > 1) {
        final period = parts[1];
        if (period == 'PM' && hour < 12) {
          hour += 12;
        } else if (period == 'AM' && hour == 12) {
          hour = 0;
        }
      }
      return hour * 60 + minute;
    } catch (_) {
      return 0; // Fallback
    }
  }
}
