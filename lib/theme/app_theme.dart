import 'package:flutter/material.dart';

import '../controllers/theme_controller.dart';
import 'app_palette.dart';

class AppTheme {
  static ThemeController? _ctrl;

  static void bind(ThemeController controller) {
    _ctrl = controller;
  }

  static AppPalette get palette => _ctrl?.palette ?? AppPalette.dark;

  static Color get bg => palette.bg;
  static Color get bgGradTop => palette.bgGradTop;
  static Color get bgGradBottom => palette.bgGradBottom;
  static Color get surface => palette.surface;
  static Color get surfaceAlt => palette.surfaceAlt;
  static Color get surfaceRaised => palette.surfaceRaised;
  static Color get border => palette.border;
  static Color get borderSoft => palette.borderSoft;
  static Color get textPrimary => palette.textPrimary;
  static Color get textSecondary => palette.textSecondary;
  static Color get textMuted => palette.textMuted;
  static Color get accent => palette.accent;
  static Color get accentOn => palette.accentOn;
  static Color get waveform => palette.waveform;
  static Color get waveformGlow => palette.waveformGlow;
  static Color get waveformDim => palette.waveformDim;
  static Color get playhead => palette.playhead;
  static Color get danger => palette.danger;
  static Color get success => palette.success;
  static Color get warning => palette.warning;
  static Color get glassFill => palette.glassFill;
  static Color get glassBorder => palette.glassBorder;
  static Color get well => palette.well;
  static Color get trough => palette.trough;

  /// Frosted login glass — light stays clear (not milky white).
  static Color get loginGlassFill =>
      palette.isDark ? const Color(0x66101820) : const Color(0x22FFFFFF);
  static Color get loginGlassBorder =>
      palette.isDark ? const Color(0x55FFFFFF) : const Color(0x66FFFFFF);

  static String get loginBgAsset =>
      palette.isDark ? 'assets/login_bg2.png' : 'assets/login_bg.png';
  static String get welcomeLottieAsset => palette.isDark
      ? 'assets/welcome_lottie2.json'
      : 'assets/welcome_lottie.json';

  // Prefer palette accents so light/dark stay coherent.
  static Color get noise => palette.noise;
  static Color get reverb => palette.reverb;
  static Color get echo => palette.echo;
  static Color get bass => palette.bass;
  static Color get treble => palette.treble;

  static const Duration animFast = Duration(milliseconds: 180);
  static const Duration anim = Duration(milliseconds: 320);
  static const Duration animSlow = Duration(milliseconds: 520);
  static const Curve curve = Curves.easeOutCubic;

  static const String fontFamily = 'NotoKufiArabic';

  static List<BoxShadow> softGlow(Color color, {double alpha = 0.35}) {
    final a = palette.isDark ? alpha * 0.4 : alpha;
    return [
      BoxShadow(
        color: color.withValues(alpha: a),
        blurRadius: palette.isDark ? 10 : 14,
        spreadRadius: 0,
      ),
    ];
  }

  static List<BoxShadow> get panelShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: palette.isDark ? 0.45 : 0.12),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: palette.isDark ? 0.25 : 0.06),
      blurRadius: 4,
      offset: const Offset(0, 1),
    ),
  ];

  static ThemeData themeData(AppPalette p) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      scaffoldBackgroundColor: p.bg,
      colorScheme: ColorScheme(
        brightness: p.brightness,
        primary: p.accent,
        onPrimary: p.accentOn,
        secondary: p.waveform,
        onSecondary: p.accentOn,
        error: p.danger,
        onError: Colors.white,
        surface: p.surface,
        onSurface: p.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.textPrimary,
        elevation: 0,
      ),
      dividerColor: p.border,
      splashFactory: InkSparkle.splashFactory,
      textTheme: _textTheme(p).apply(fontFamily: fontFamily),
    );
    return base;
  }

  static ThemeData get dark => themeData(AppPalette.dark);
  static ThemeData get light => themeData(AppPalette.light);

  static TextTheme _textTheme(AppPalette p) => TextTheme(
    displayLarge: TextStyle(fontFamily: fontFamily, color: p.textPrimary),
    displayMedium: TextStyle(fontFamily: fontFamily, color: p.textPrimary),
    displaySmall: TextStyle(fontFamily: fontFamily, color: p.textPrimary),
    headlineLarge: TextStyle(fontFamily: fontFamily, color: p.textPrimary),
    headlineMedium: TextStyle(fontFamily: fontFamily, color: p.textPrimary),
    headlineSmall: TextStyle(fontFamily: fontFamily, color: p.textPrimary),
    titleLarge: TextStyle(
      fontFamily: fontFamily,
      color: p.textPrimary,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(
      fontFamily: fontFamily,
      color: p.textPrimary,
      fontWeight: FontWeight.w700,
    ),
    titleSmall: TextStyle(
      fontFamily: fontFamily,
      color: p.textPrimary,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: TextStyle(fontFamily: fontFamily, color: p.textPrimary),
    bodyMedium: TextStyle(
      fontFamily: fontFamily,
      color: p.textPrimary,
      letterSpacing: 0.1,
    ),
    bodySmall: TextStyle(fontFamily: fontFamily, color: p.textSecondary),
    labelLarge: TextStyle(
      fontFamily: fontFamily,
      color: p.textPrimary,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: TextStyle(fontFamily: fontFamily, color: p.textSecondary),
    labelSmall: TextStyle(fontFamily: fontFamily, color: p.textMuted),
  );
}
