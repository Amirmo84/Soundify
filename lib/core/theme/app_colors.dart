import 'package:flutter/material.dart';

/// Brand palette for Soundify.
///
/// Only raw colors live here; [AppTheme] maps them onto Material 3 roles.
abstract final class AppPalette {
  /// Primary brand accent (violet) — buttons, active tabs, slider, highlights.
  static const brand = Color(0xFF7C5CFF);
  static const brandLight = Color(0xFFA996FF);

  /// Secondary accent (pink) — gradients on covers / player background.
  static const accent = Color(0xFFFF5C8A);

  // Dark surfaces (near-black, slightly cool) — a music app lives in dark mode.
  static const darkBackground = Color(0xFF0E0E13);
  static const darkSurface = Color(0xFF16161D);
  static const darkSurfaceHigh = Color(0xFF1F1F29);
  static const darkSurfaceHighest = Color(0xFF2A2A36);
  static const darkOnSurface = Color(0xFFF3F2F8);
  static const darkOnSurfaceVariant = Color(0xFFA8A6B8);
  static const darkOutline = Color(0xFF3A3947);

  // Light surfaces.
  static const lightBackground = Color(0xFFF7F6FB);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceHigh = Color(0xFFF0EEF7);
  static const lightSurfaceHighest = Color(0xFFE6E3F0);
  static const lightOnSurface = Color(0xFF16151F);
  static const lightOnSurfaceVariant = Color(0xFF5E5B70);
  static const lightOutline = Color(0xFFD4D1E0);

  static const success = Color(0xFF2EBD85);
  static const error = Color(0xFFFF5A5F);

  // Bottom message backgrounds (white text/icon on top, same in both themes;
  // a shade darker than success/error so white text stays readable).
  static const messageSuccess = Color(0xFF1E8A57);
  static const messageError = Color(0xFFD93F45);
  static const messageInfo = Color(0xFF3F51B5);
}

/// Spacing scale (logical pixels).
abstract final class Space {
  static const s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0, s20 = 20.0;
  static const s24 = 24.0, s32 = 32.0, s48 = 48.0;
}

/// Corner radius scale.
abstract final class Radii {
  static const sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0;
}
