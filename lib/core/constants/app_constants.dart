/// Centralized class for all application constants.
class AppConstants {
  // Roles
  static const String roleUser = 'user';
  static const String roleAdmin = 'admin';

  // Report Statuses
  static const String statusPending = 'pending';
  static const String statusInProgress = 'in_progress';
  static const String statusResolved = 'resolved';
  static const String statusRejected = 'rejected';

  // Report Priorities
  static const String priorityLow = 'low';
  static const String priorityMedium = 'medium';
  static const String priorityHigh = 'high';

  // Bin Capacities
  static const String capacitySmall = 'small';
  static const String capacityMedium = 'medium';
  static const String capacityLarge = 'large';

  // Bin Fill Levels (binary: a bin is either fine or needs emptying)
  static const String fillEmpty = 'empty';
  static const String fillFull = 'full';

  // Bin Statuses
  static const String binStatusActive = 'active';
  static const String binStatusDamaged = 'damaged';
  static const String binStatusRemoved = 'removed';

  // Notification Types
  static const String notificationAnnouncement = 'announcement';
  static const String notificationStatusUpdate = 'status_update';
  static const String notificationSchedule = 'schedule';
}
