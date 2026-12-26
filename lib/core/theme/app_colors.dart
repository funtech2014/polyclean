import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand blue scale
  static const Color primary = Color(0xFF1461D2);
  static const Color primaryDark = Color(0xFF0A3B87);
  static const Color primaryLight = Color(0xFF4E8DF5);
  static const Color primarySurface = Color(0xFFEAF1FE);
  static const Color primaryPressed = Color(0xFF0F4FB0);
  static const Color primaryTint = Color(0xFFD6E4FB);

  // Neutrals
  static const Color ink = Color(0xFF0B1220);
  static const Color body = Color(0xFF4B5768);
  static const Color muted = Color(0xFF8D97AA);
  static const Color background = Color(0xFFF5F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFF1F4F9);
  static const Color border = Color(0xFFE7EAF0);
  static const Color borderStrong = Color(0xFFD7DCE6);

  // Font Sizes
  static const double sizeH1 = 28.0;
  static const double sizeH2 = 22.0;
  static const double sizeH3 = 18.0;
  static const double sizeSubhead = 16.0;
  static const double sizeBodyLarge = 14.0;
  static const double sizeBodyMedium = 12.0;
  static const double sizeEyebrow = 10.0;
  static const double sizeEyebrowSmall = 9.0;
  static const double sizeBadge = 8.0;

  // Status mapping (Untitled-UI-style saturation, tuned for a fintech/SaaS feel)
  static const Color success = Color(0xFF17B26A);
  static const Color warning = Color(0xFFF79009);
  static const Color info = Color(0xFF0BA5EC);
  static const Color danger = Color(0xFFF04438);

  // Secondary accent, used for the "general/broadcast" classification and any
  // non-status decorative accents that need to sit apart from brand blue.
  static const Color accentPurple = Color(0xFF7A5AF8);
  static const Color accentPurpleSurface = Color(0xFFF4F3FF);

  /// Status-to-color helper method.
  static Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return warning;
      case 'in_progress':
      case 'in progress':
        return info;
      case 'resolved':
        return success;
      case 'rejected':
        return danger;
      default:
        return body;
    }
  }

  /// Status-to-surface-tint helper method.
  static Color getStatusSurfaceColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFFFF3E8); // soft amber
      case 'in_progress':
      case 'in progress':
        return const Color(0xFFE7F6FE); // soft sky blue
      case 'resolved':
        return const Color(0xFFE5FAF0); // soft green
      case 'rejected':
        return const Color(0xFFFFECEB); // soft red
      default:
        return surfaceAlt;
    }
  }

  /// Bin fill-level-to-color helper method. Binary model: a bin is either
  /// Full (needs emptying) or treated as fine — any other/legacy value
  /// defensively falls back to the "fine" treatment.
  static Color getFillLevelColor(String fillLevel) {
    return fillLevel.toLowerCase() == 'full' ? danger : success;
  }

  /// Fill-level-to-surface-tint helper method.
  static Color getFillLevelSurfaceColor(String fillLevel) {
    return fillLevel.toLowerCase() == 'full'
        ? const Color(0xFFFFECEB)
        : const Color(0xFFE5FAF0);
  }
}
