import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const _primary = Color(0xFF172B26);
  static const _accent = Color(0xFFC5A059);
  static const _ink = Color(0xFF202422);

  static const muted = Color(0xFF565D58);
  static const line = Color(0xFFE3DCCD);
  static const heading = TextStyle(
    fontFamily: 'Poppins',
    fontFamilyFallback: ['Noto Sans Malayalam'],
    fontWeight: FontWeight.bold,
    color: _primary,
    height: 1.15,
  );

  static final light = ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins',
    fontFamilyFallback: const ['Noto Sans Malayalam'],
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        disabledForegroundColor: const Color(0xFF505750),
        disabledBackgroundColor: const Color(0xFFE8EBE6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    scaffoldBackgroundColor: const Color(0xFFF8F5EE),
    colorScheme: ColorScheme.fromSeed(
      seedColor: _primary,
      primary: _primary,
      onPrimary: Colors.white,
      secondary: _accent,
      onSecondary: _ink,
      surface: Colors.white,
      onSurface: _ink,
      error: const Color(0xFFB42318),
      onError: Colors.white,
    ),
  );
}
