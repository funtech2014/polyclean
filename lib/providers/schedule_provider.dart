import 'package:flutter/material.dart';
import '../models/schedule_model.dart';
import '../services/schedule_service.dart';

/// Provider managing active schedules, zone coverage, and upcoming collections.
class ScheduleProvider extends ChangeNotifier {
  final ScheduleService _scheduleService;

  bool _isLoading = false;
  String? _errorMessage;

  ScheduleProvider(this._scheduleService);

  // Getters
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Exposes the stream of all collection schedules.
  Stream<List<ScheduleModel>> streamSchedules() {
    return _scheduleService.streamSchedules();
  }

  /// Exposes the stream of schedules for a specific zone.
  Stream<List<ScheduleModel>> streamSchedulesForZone(String zone) {
    return _scheduleService.streamSchedulesForZone(zone);
  }

  /// Adds a new collection schedule.
  Future<void> addSchedule(ScheduleModel schedule) async {
    _setLoading(true);
    _clearError();
    try {
      await _scheduleService.addSchedule(schedule);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Updates an existing collection schedule.
  Future<void> updateSchedule(ScheduleModel schedule) async {
    _setLoading(true);
    _clearError();
    try {
      await _scheduleService.updateSchedule(schedule);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Toggles whether a collection schedule is active or disabled.
  Future<void> toggleActive(String scheduleId, bool isActive) async {
    _setLoading(true);
    _clearError();
    try {
      await _scheduleService.toggleActive(scheduleId, isActive);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Deletes a schedule.
  Future<void> deleteSchedule(String scheduleId) async {
    _setLoading(true);
    _clearError();
    try {
      await _scheduleService.deleteSchedule(scheduleId);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Identifies the next upcoming active collection schedule based on calendar weekdays.
  ScheduleModel? getNextCollection(List<ScheduleModel> schedules) {
    return _scheduleService.nextCollection(schedules);
  }

  // State helpers
  void _setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  void _setError(String msg) {
    _errorMessage = msg;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
