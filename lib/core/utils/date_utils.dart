import 'package:intl/intl.dart';

/// Utilities for handling Postgres timestamp conversion and formatting.
class AppDateUtils {
  /// Safely converts a dynamic Supabase/Postgres value (ISO8601 String,
  /// DateTime, or null) to a local DateTime.
  static DateTime? parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value.toLocal();
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }

  /// Converts a DateTime to an ISO8601 UTC string for storage in a Postgres
  /// `timestamptz` column (nullable).
  static String? toTimestamp(DateTime? dateTime) {
    if (dateTime == null) return null;
    return dateTime.toUtc().toIso8601String();
  }

  /// Client-side stand-in for Firestore's `FieldValue.serverTimestamp()` —
  /// Postgres has no request-time server sentinel over PostgREST, so we stamp
  /// with the device's current UTC time instead.
  static String serverTimestamp() => DateTime.now().toUtc().toIso8601String();

  /// Formats a DateTime into a readable string (e.g., "July 19, 2026, 03:41 AM").
  static String formatFullDateTime(DateTime? dateTime) {
    if (dateTime == null) return 'N/A';
    return DateFormat('MMMM d, yyyy, hh:mm a').format(dateTime);
  }

  /// Formats a DateTime into a short readable string (e.g., "19/07/2026").
  static String formatShortDate(DateTime? dateTime) {
    if (dateTime == null) return 'N/A';
    return DateFormat('dd/MM/yyyy').format(dateTime);
  }
}
