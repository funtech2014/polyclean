import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static TextStyle get h1 => GoogleFonts.sora(
        fontSize: AppColors.sizeH1,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
        letterSpacing: -0.6,
        height: 1.2,
      );

  static TextStyle get h2 => GoogleFonts.sora(
        fontSize: AppColors.sizeH2,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
        letterSpacing: -0.4,
        height: 1.3,
      );

  static TextStyle get h3 => GoogleFonts.sora(
        fontSize: AppColors.sizeH3,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
        letterSpacing: -0.2,
        height: 1.3,
      );

  static TextStyle get subhead => GoogleFonts.sora(
        fontSize: AppColors.sizeSubhead,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
        letterSpacing: -0.1,
        height: 1.4,
      );

  static TextStyle get bodyLarge => GoogleFonts.inter(
        fontSize: AppColors.sizeBodyLarge,
        fontWeight: FontWeight.w500,
        color: AppColors.body,
        height: 1.5,
      );

  static TextStyle get bodyMedium => GoogleFonts.inter(
        fontSize: AppColors.sizeBodyMedium,
        fontWeight: FontWeight.w500,
        color: AppColors.body,
        height: 1.5,
      );

  static TextStyle get eyebrow => GoogleFonts.inter(
        fontSize: AppColors.sizeEyebrow,
        fontWeight: FontWeight.w700,
        color: AppColors.muted,
        letterSpacing: 0.8,
        height: 1.6,
      );

  /// Large tabular numerals for dashboard metrics / stat tiles.
  static TextStyle get statNumber => GoogleFonts.sora(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
        letterSpacing: -0.8,
        height: 1.1,
      );

  // Quick helper overrides for specific colors
  static TextStyle get h1Primary => h1.copyWith(color: AppColors.primary);
  static TextStyle get h2White => h2.copyWith(color: Colors.white);
  static TextStyle get h3White => h3.copyWith(color: Colors.white);
  static TextStyle get subheadPrimary => subhead.copyWith(color: AppColors.primary);
  static TextStyle get subheadWhite => subhead.copyWith(color: Colors.white);
  static TextStyle get bodyLargeWhite => bodyLarge.copyWith(color: Colors.white);
  static TextStyle get bodyMediumMuted => bodyMedium.copyWith(color: AppColors.muted);
  static TextStyle get bodyMediumPrimary => bodyMedium.copyWith(color: AppColors.primary);
  static TextStyle get bodyMediumSuccess => bodyMedium.copyWith(color: AppColors.success);
  static TextStyle get statNumberWhite => statNumber.copyWith(color: Colors.white);
}
