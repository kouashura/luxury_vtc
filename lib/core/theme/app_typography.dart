import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTypography {
  // Display — Cormorant Garamond (élégance classique)
  static TextStyle get displayLarge => GoogleFonts.cormorantGaramond(
    fontSize: 48, fontWeight: FontWeight.w300,
    color: AppColors.textPrimary, letterSpacing: 2.0,
  );

  static TextStyle get displayMedium => GoogleFonts.cormorantGaramond(
    fontSize: 36, fontWeight: FontWeight.w400,
    color: AppColors.textPrimary, letterSpacing: 1.5,
  );

  // Titres — Playfair Display
  static TextStyle get headlineLarge => GoogleFonts.playfairDisplay(
    fontSize: 28, fontWeight: FontWeight.w600,
    color: AppColors.textPrimary, letterSpacing: 0.5,
  );

  static TextStyle get headlineMedium => GoogleFonts.playfairDisplay(
    fontSize: 22, fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  // Corps — Jost (moderne, lisible)
  static TextStyle get bodyLarge => GoogleFonts.jost(
    fontSize: 16, fontWeight: FontWeight.w400,
    color: AppColors.textPrimary, letterSpacing: 0.3,
  );

  static TextStyle get bodyMedium => GoogleFonts.jost(
    fontSize: 14, fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  // Labels — espacement large
  static TextStyle get labelGold => GoogleFonts.jost(
    fontSize: 12, fontWeight: FontWeight.w500,
    color: AppColors.primaryGold,
    letterSpacing: 2.5,
  );

  static TextStyle get labelMuted => GoogleFonts.jost(
    fontSize: 11, fontWeight: FontWeight.w400,
    color: AppColors.textMuted, letterSpacing: 1.5,
  );

  // Prix
  static TextStyle get price => GoogleFonts.playfairDisplay(
    fontSize: 24, fontWeight: FontWeight.w700,
    color: AppColors.primaryGold,
  );
}