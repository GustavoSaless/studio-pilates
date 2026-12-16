import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bege, branco, verde-sálvia e detalhes em dourado.
class AppColors {
  static const ink = Color(0xFF26302B);
  static const background = Color(0xFFF7F4EE); // bege claro
  static const surface = Colors.white;
  static const primary = Color(0xFF4E6E5D); // verde-sálvia escuro (contraste AA)
  static const primarySoft = Color(0xFFE7EFE9);
  static const gold = Color(0xFF9C7A3C); // dourado discreto
  static const goldSoft = Color(0xFFF5EDDD);
  static const muted = Color(0xFF6A6F69);
  static const line = Color(0xFFE6E0D4);
  static const success = Color(0xFF2F6E48);
  static const successSoft = Color(0xFFE3F0E7);
  static const warning = Color(0xFF8A5A0B);
  static const warningSoft = Color(0xFFFBEFD9);
  static const info = Color(0xFF2D5677);
  static const infoSoft = Color(0xFFE6EEF5);
  static const danger = Color(0xFFA23B22);
  static const dangerSoft = Color(0xFFF9E1DA);
  static const neutralSoft = Color(0xFFF0EDE6);
}

TextStyle heading(double size, {Color color = AppColors.ink, FontWeight weight = FontWeight.w700}) =>
    GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: weight, color: color, height: 1.2);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.primary).copyWith(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.gold,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    outlineVariant: AppColors.line,
  );
  final radius = BorderRadius.circular(12);
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c, width: w));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    textTheme: GoogleFonts.plusJakartaSansTextTheme()
        .apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    dividerColor: AppColors.line,
    dividerTheme: const DividerThemeData(color: AppColors.line, space: 1),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.ink,
    ),
    cardTheme: const CardThemeData(color: Colors.white, surfaceTintColor: Colors.transparent),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(AppColors.line),
      enabledBorder: border(AppColors.line),
      focusedBorder: border(AppColors.primary, 1.5),
      errorBorder: border(Colors.red.shade300),
      labelStyle: const TextStyle(color: AppColors.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: const BorderSide(color: AppColors.line),
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.primarySoft,
      side: const BorderSide(color: AppColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
