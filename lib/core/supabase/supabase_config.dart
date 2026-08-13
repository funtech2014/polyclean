import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase project connection details and shared client accessor.
///
/// The anon/publishable key is safe to ship in the client — it only grants
/// what Row Level Security policies on the Supabase project allow.
class SupabaseConfig {
  static const String url = 'https://your-project-ref.supabase.co';
  static const String anonKey = 'your-supabase-publishable-key';

  static Future<void> initialize() async {
    await Supabase.initialize(url: url, anonKey: anonKey);
  }
}

/// Shorthand accessor for the initialized Supabase client, mirroring the
/// convenience of `FirebaseFirestore.instance` used throughout the app.
SupabaseClient get supabase => Supabase.instance.client;
