// lib/core/theme/app_theme.dart
//
// Material 3 dark theme for Sleep Lock.
//
// Design philosophy:
//   - Pure black (#000000) for OLED efficiency and sleep-friendly display
//   - Deep indigo/violet accent for a calming, night-sky aesthetic
//   - Inter font for clean, modern readability
//   - Minimal surface colours — this is a discipline tool, not a social app

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// The single source of truth for all visual styling in Sleep Lock.
abstract final class AppTheme {
  // ──────────────────────────────────────────────────────────────────────────
  // COLOUR PALETTE
  // ──────────────────────────────────────────────────────────────────────────

  /// Pure black — OLED-efficient background for the lock screen.
  static const Color black        = Color(0xFF000000);

  /// Deep navy surface for cards and containers.
  static const Color surfaceDark  = Color(0xFF0A0E1A);

  /// Slightly elevated surface for inputs and cards.
  static const Color surfaceMid   = Color(0xFF111827);

  /// Muted border / divider colour.
  static const Color borderColor  = Color(0xFF1E2A3A);

  /// Primary accent — calming deep violet.
  static const Color accentPrimary   = Color(0xFF6C63FF);

  /// Secondary accent — soft indigo for highlighted states.
  static const Color accentSecondary = Color(0xFF4ECDC4);

  /// Warning / danger colour for the removal flow.
  static const Color dangerColor  = Color(0xFFFF4757);

  /// Text colours.
  static const Color textPrimary   = Color(0xFFF0F4FF);
  static const Color textSecondary = Color(0xFF8B9AB8);
  static const Color textMuted     = Color(0xFF4A5568);

  // ──────────────────────────────────────────────────────────────────────────
  // THEME DATA
  // ──────────────────────────────────────────────────────────────────────────

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.dark(
      brightness:   Brightness.dark,
      primary:      accentPrimary,
      secondary:    accentSecondary,
      surface:      surfaceMid,
      error:        dangerColor,
      onPrimary:    textPrimary,
      onSecondary:  textPrimary,
      onSurface:    textPrimary,
      onError:      textPrimary,
    );

    final baseTextTheme = GoogleFonts.interTextTheme(ThemeData.dark().textTheme);

    return ThemeData(
      useMaterial3:  true,
      brightness:    Brightness.dark,
      colorScheme:   colorScheme,
      scaffoldBackgroundColor: surfaceDark,
      canvasColor:   surfaceDark,

      // ── Typography ─────────────────────────────────────────────────────────
      textTheme: baseTextTheme.copyWith(
        displayLarge:  baseTextTheme.displayLarge?.copyWith(color: textPrimary, fontWeight: FontWeight.w700),
        displayMedium: baseTextTheme.displayMedium?.copyWith(color: textPrimary, fontWeight: FontWeight.w600),
        headlineLarge: baseTextTheme.headlineLarge?.copyWith(color: textPrimary, fontWeight: FontWeight.w700),
        headlineMedium:baseTextTheme.headlineMedium?.copyWith(color: textPrimary, fontWeight: FontWeight.w600),
        bodyLarge:     baseTextTheme.bodyLarge?.copyWith(color: textPrimary),
        bodyMedium:    baseTextTheme.bodyMedium?.copyWith(color: textSecondary),
        labelLarge:    baseTextTheme.labelLarge?.copyWith(color: textPrimary, fontWeight: FontWeight.w600, letterSpacing: 0.5),
      ),

      // ── AppBar ─────────────────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceDark,
        foregroundColor: textPrimary,
        elevation:       0,
        centerTitle:     true,
        titleTextStyle:  GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: 0.3,
        ),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
      ),

      // ── Cards ──────────────────────────────────────────────────────────────
      cardTheme: CardThemeData(
        color:        surfaceMid,
        elevation:    0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderColor, width: 1),
        ),
        margin: const EdgeInsets.all(0),
      ),

      // ── Elevated Buttons ───────────────────────────────────────────────────
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentPrimary,
          foregroundColor: textPrimary,
          minimumSize:     const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation:       0,
          textStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.5),
        ),
      ),

      // ── Outlined Buttons ───────────────────────────────────────────────────
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          minimumSize:     const Size(double.infinity, 54),
          side:            const BorderSide(color: borderColor, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),

      // ── Text Buttons ───────────────────────────────────────────────────────
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accentPrimary,
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),

      // ── Input Fields ───────────────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled:          true,
        fillColor:       surfaceDark,
        contentPadding:  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle:       GoogleFonts.inter(color: textMuted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:   const BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:   const BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:   const BorderSide(color: accentPrimary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:   const BorderSide(color: dangerColor),
        ),
      ),

      // ── Switch ─────────────────────────────────────────────────────────────
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? accentPrimary : textMuted),
        trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
            ? accentPrimary.withAlpha(77)
            : borderColor),
      ),

      // ── Divider ─────────────────────────────────────────────────────────────
      dividerTheme: const DividerThemeData(
        color:     borderColor,
        thickness: 1,
        space:     1,
      ),

      // ── Snack Bar ──────────────────────────────────────────────────────────
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceMid,
        contentTextStyle: GoogleFonts.inter(color: textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SHARED DECORATIONS (re-usable across screens)
  // ──────────────────────────────────────────────────────────────────────────

  /// A consistent gradient for card backgrounds.
  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end:   Alignment.bottomRight,
    colors: [Color(0xFF111827), Color(0xFF0A0E1A)],
  );

  /// The full-screen gradient for the lock screen.
  static const LinearGradient lockScreenGradient = LinearGradient(
    begin: Alignment.topCenter,
    end:   Alignment.bottomCenter,
    colors: [Color(0xFF000000), Color(0xFF050A15), Color(0xFF000000)],
    stops: [0.0, 0.5, 1.0],
  );
}
