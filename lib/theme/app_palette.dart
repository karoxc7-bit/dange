import 'package:flutter/material.dart';

/// Shared studio palette — light & dark share the login warm / gold language.
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.bg,
    required this.bgGradTop,
    required this.bgGradBottom,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceRaised,
    required this.border,
    required this.borderSoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentOn,
    required this.waveform,
    required this.waveformGlow,
    required this.waveformDim,
    required this.playhead,
    required this.danger,
    required this.success,
    required this.warning,
    required this.noise,
    required this.reverb,
    required this.echo,
    required this.bass,
    required this.treble,
    required this.glassFill,
    required this.glassBorder,
    required this.well,
    required this.trough,
  });

  final Brightness brightness;
  final Color bg;
  final Color bgGradTop;
  final Color bgGradBottom;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceRaised;
  final Color border;
  final Color borderSoft;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentOn;
  final Color waveform;
  final Color waveformGlow;
  final Color waveformDim;
  final Color playhead;
  final Color danger;
  final Color success;
  final Color warning;
  final Color noise;
  final Color reverb;
  final Color echo;
  final Color bass;
  final Color treble;
  final Color glassFill;
  final Color glassBorder;

  /// Recessed canvas for waveform / spectrum / VU.
  final Color well;

  /// Inset track / segment trough behind sliders & toggles.
  final Color trough;

  bool get isDark => brightness == Brightness.dark;

  /// True dark studio — cool charcoal; gold only for accents, not washes.
  static const dark = AppPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF07090C),
    bgGradTop: Color(0xFF10141A),
    bgGradBottom: Color(0xFF050608),
    surface: Color(0xFF11161E),
    surfaceAlt: Color(0xFF171D27),
    surfaceRaised: Color(0xFF1E2530),
    border: Color(0xFF2C3544),
    borderSoft: Color(0xFF1C232E),
    textPrimary: Color(0xFFF0F3F7),
    textSecondary: Color(0xFF9AA6B6),
    textMuted: Color(0xFF667385),
    // Muted brass — less yellow wash when used at low alpha.
    accent: Color(0xFFD4A84A),
    accentOn: Color(0xFF0C0E12),
    waveform: Color(0xFF2EE6C8),
    waveformGlow: Color(0xFF14B8A6),
    waveformDim: Color(0xFF0F4A45),
    playhead: Color(0xFFFFFFFF),
    danger: Color(0xFFFF4D5A),
    success: Color(0xFF34D399),
    warning: Color(0xFFE0B04A),
    noise: Color(0xFFE09A3A),
    reverb: Color(0xFFB56CFF),
    echo: Color(0xFF4D9FFF),
    bass: Color(0xFF34D399),
    treble: Color(0xFFFF5A5A),
    // Opaque cool glass so backdrop warmth cannot bleach panels.
    glassFill: Color(0xE80E1218),
    glassBorder: Color(0x33FFFFFF),
    well: Color(0xFF0A1018),
    trough: Color(0xFF0D1219),
  );

  /// Warm light — cream paper + gold, pairs with the login art.
  static const light = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFF6EEE2),
    bgGradTop: Color(0xFFFFF8EE),
    bgGradBottom: Color(0xFFEDE3D4),
    surface: Color(0xFFFFFBF5),
    surfaceAlt: Color(0xFFF3EADF),
    surfaceRaised: Color(0xFFE8DDCF),
    border: Color(0xFFD2C0A4),
    borderSoft: Color(0xFFE2D4C0),
    textPrimary: Color(0xFF1A120C),
    textSecondary: Color(0xFF5C4A38),
    textMuted: Color(0xFF8A7864),
    accent: Color(0xFFC4922A),
    accentOn: Color(0xFFFFF8EE),
    waveform: Color(0xFF0A6B5C),
    waveformGlow: Color(0xFF0F8A7A),
    // Dark enough to read on cream wells.
    waveformDim: Color(0xFF1F5C54),
    playhead: Color(0xFF1A120C),
    danger: Color(0xFFD93645),
    success: Color(0xFF159A6A),
    warning: Color(0xFFC4922A),
    noise: Color(0xFFD97706),
    reverb: Color(0xFF9333EA),
    echo: Color(0xFF2563EB),
    bass: Color(0xFF059669),
    treble: Color(0xFFDC2626),
    glassFill: Color(0xE6FFFBF5),
    glassBorder: Color(0x99C4922A),
    well: Color(0xFFE6DDD0),
    trough: Color(0xFFD9CFC0),
  );
}
