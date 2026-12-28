import 'package:flutter/material.dart';

/// Official RenTell "Cyber Lime" palette and functional tokens.
class AppColors {
  AppColors._();

  // Brand — Cyber Lime (user-provided palette)
  static const Color cyberInk = Color(0xFF0B1405);
  static const Color forestDeep = Color(0xFF1F3D0D);
  static const Color olive = Color(0xFF4A7C0E);
  static const Color limeNeon = Color(0xFF8FD728);
  static const Color limeSoft = Color(0xFFC7F45B);
  static const Color limeCream = Color(0xFFEAFED6);

  // Functional light theme
  static const Color background = Color(0xFFF7FBEE);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFEFF7E2);
  static const Color textPrimary = Color(0xFF0B1405);
  static const Color textSecondary = Color(0xFF4E5F46);
  static const Color outline = Color(0xFFD5E4C3);
  static const Color disabledBg = Color(0xFFE4EBD9);
  static const Color disabledText = Color(0xFF8A9781);

  // Semantic status tones
  static const Color successBg = Color(0xFFDDF7C0);
  static const Color successText = Color(0xFF1F4D0A);
  static const Color warningBg = Color(0xFFFFF3C4);
  static const Color warningText = Color(0xFF7A4B00);
  static const Color dangerBg = Color(0xFFFDE2E1);
  static const Color dangerText = Color(0xFF9B1C1C);
  static const Color infoBg = Color(0xFFE3EEFF);
  static const Color infoText = Color(0xFF1D4ED8);
  static const Color neutralBg = Color(0xFFE8EDE2);
  static const Color neutralText = Color(0xFF3F4A3A);
  static const Color missingBg = Color(0xFFFFE8B3);
  static const Color missingText = Color(0xFF7A4B00);

  static const Color danger = Color(0xFFB3261E);

  // Brand hero gradient (splash / auth / dashboard hero)
  static const LinearGradient heroGradient = LinearGradient(
    colors: <Color>[cyberInk, forestDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
