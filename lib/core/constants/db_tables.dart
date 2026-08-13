/// Centralized Supabase/Postgres table name constants, mirroring the old
/// FirestorePaths helper so call sites read the same way.
class DbTables {
  static const String profiles = 'profiles';
  static const String reports = 'reports';
  static const String bins = 'bins';
  static const String schedules = 'schedules';
  static const String campuses = 'campuses';
  static const String notifications = 'notifications';
}
