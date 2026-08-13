import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';

/// Pure service handling Supabase Storage operations.
class StorageService {
  /// Bucket every upload path (e.g. `polyclean/reports/xyz.jpg`) is stored under.
  static const String bucket = 'polyclean';

  /// Uploads a file to the specified Storage path and returns its public URL.
  Future<String> uploadImage(File file, String path) async {
    try {
      await supabase.storage.from(bucket).upload(
            path,
            file,
            fileOptions: const FileOptions(upsert: true),
          );
      return supabase.storage.from(bucket).getPublicUrl(path);
    } catch (e) {
      throw 'Failed to upload image: ${e.toString()}';
    }
  }

  /// Deletes a file from Storage given its absolute public URL.
  Future<void> deleteImage(String url) async {
    try {
      if (url.trim().isEmpty) return;
      final marker = '/object/public/$bucket/';
      final idx = url.indexOf(marker);
      if (idx == -1) return;
      final path = Uri.decodeFull(url.substring(idx + marker.length));
      await supabase.storage.from(bucket).remove([path]);
    } catch (e) {
      // Catch and print to console, don't crash if already deleted
      print('Warning: Failed to delete image from storage: $e');
    }
  }
}
