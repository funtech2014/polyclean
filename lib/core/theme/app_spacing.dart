import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppSpacing {
  AppSpacing._();

  // Tight Spacing Grid Systems (Multiples of 4)
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;

  // Reusable legacy naming tokens mapped to standard tight grid
  static const double xs4 = 4.0;
  static const double s8 = 8.0;
  static const double sm12 = 12.0;
  static const double md16 = 16.0;
  static const double lg20 = 20.0;
  static const double xl24 = 24.0;
  static const double xxl32 = 32.0;
  static const double xxxl40 = 40.0;

  // Layout specifics
  static const double screenHorizontalPadding = 16.0;
  static const double screenVerticalPadding = 12.0;
  static const double cardVerticalGap = 8.0;
  static const double cardRadius = 16.0;

  /// Roomier radius used by the refreshed card surfaces. Kept separate from
  /// [cardRadius] so older/denser surfaces can stay tighter.
  static const double cardRadiusLg = 20.0;
  static const double tileRadius = 12.0;

  /// Radius for the tinted icon "chips" that lead a card or list row.
  static const double iconBadgeRadius = 14.0;
  static const double buttonRadius = 12.0;
  static const double inputRadius = 12.0;
  static const double chipRadius = 999.0;

  // Reusable Structural Gaps
  static const SizedBox gapTight = SizedBox(height: sm, width: sm);
  static const SizedBox gapMedium = SizedBox(height: md, width: md);

  // High-density paddings
  static const EdgeInsets edgeInsetsScreen = EdgeInsets.symmetric(
    horizontal: lg,
    vertical: md,
  );
  static const EdgeInsets edgeInsetsCard = EdgeInsets.all(md);

  // Soft-shadow presets — a single source of truth for the ambient shadows
  // that used to be hand-rolled with one-off opacity values on every screen.
  // Neutral ink-based tint reads as a softer, more premium shadow than the
  // previous primary-tinted ones.
  static const List<BoxShadow> shadowCard = [
    BoxShadow(color: Color(0x0A0B1220), blurRadius: 24, offset: Offset(0, 8)),
  ];

  static const List<BoxShadow> shadowTight = [
    BoxShadow(color: Color(0x080B1220), blurRadius: 10, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> shadowFloating = [
    BoxShadow(color: Color(0x1F0B1220), blurRadius: 28, offset: Offset(0, 12)),
  ];

  /// Two-layer ambient shadow: a tight contact shadow plus a wide soft falloff.
  /// Reads noticeably more "lifted" than a single blur, without going dark.
  static const List<BoxShadow> shadowSoft = [
    BoxShadow(color: Color(0x0D0B1220), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F0B1220), blurRadius: 20, offset: Offset(0, 6)),
  ];

  static List<BoxShadow> shadowHeader({Color tint = AppColors.primaryDark}) => [
    BoxShadow(
      color: tint.withOpacity(0.28),
      blurRadius: 24,
      offset: const Offset(0, 12),
    ),
  ];
}
