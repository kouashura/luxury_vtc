import 'package:flutter/material.dart';

class AppColors {
  // Couleurs primaires — Noir & Or
  static const Color primaryBlack   = Color(0xFF0A0A0A);
  static const Color primaryGold    = Color(0xFFC9A84C);
  static const Color goldLight      = Color(0xFFE8C97A);
  static const Color goldDark       = Color(0xFF8B6914);

  // Fonds
  static const Color backgroundDark  = Color(0xFF111111);
  static const Color backgroundCard  = Color(0xFF1A1A1A);
  static const Color backgroundModal = Color(0xFF222222);

  // Textes
  static const Color textPrimary     = Color(0xFFF5F0E8);
  static const Color textSecondary   = Color(0xFFADA89D);
  static const Color textMuted       = Color(0xFF6B6660);

  // Statuts
  static const Color success         = Color(0xFF2ECC71);
  static const Color warning         = Color(0xFFF39C12);
  static const Color error           = Color(0xFFE74C3C);
  static const Color info            = Color(0xFF3498DB);

  // Gradient or signature
  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFC9A84C), Color(0xFFE8C97A), Color(0xFFC9A84C)],
    stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient darkGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1A1A1A), Color(0xFF0A0A0A)],
  );
}