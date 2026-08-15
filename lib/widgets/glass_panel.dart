import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/theme_controller.dart';
import '../theme/app_theme.dart';

/// Frosted glass chrome matching the login panels.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.padding,
    this.borderColor,
    this.borderWidth = 1,
    this.blurSigma = 16,
    this.fill,
    this.clipBehavior = Clip.antiAlias,
    this.shadow = true,
    this.tint,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final double borderWidth;
  final double blurSigma;
  final Color? fill;
  final Clip clipBehavior;
  final bool shadow;

  /// Soft color wash over the glass (effect accent, waveform, etc.).
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeController>();
    final radius = BorderRadius.circular(borderRadius);
    final dark = AppTheme.palette.isDark;
    final baseFill = fill ?? AppTheme.glassFill;
    final edge = borderColor ?? AppTheme.glassBorder;

    final Color top;
    final Color mid;
    final Color bottom;
    if (dark) {
      // Deep charcoal glass — almost no warm wash from tint/backdrop.
      top = Color.lerp(
            const Color(0xE0121620),
            tint ?? Colors.white,
            tint != null ? 0.06 : 0.03,
          ) ??
          baseFill;
      mid = Color.lerp(baseFill, const Color(0xFF0C0F14), 0.35) ?? baseFill;
      bottom = Color.lerp(baseFill, const Color(0xFF05070A), 0.65) ?? baseFill;
    } else {
      // Warm cream paper glass — same language as the settings sheet.
      final creamTop = const Color(0xF2FFFBF5);
      final creamMid = Color.lerp(
            AppTheme.surface,
            AppTheme.surfaceAlt,
            0.35,
          ) ??
          baseFill;
      final creamBottom = Color.lerp(AppTheme.bg, AppTheme.surfaceAlt, 0.4) ??
          baseFill;
      top = Color.lerp(
            creamTop,
            tint ?? AppTheme.accent,
            tint != null ? 0.04 : 0.0,
          ) ??
          creamTop;
      mid = Color.lerp(baseFill, creamMid, 0.65) ?? creamMid;
      bottom = Color.lerp(creamBottom, tint ?? creamBottom, tint != null ? 0.03 : 0) ??
          creamBottom;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.55 : 0.14),
                  blurRadius: dark ? 20 : 16,
                  offset: Offset(0, dark ? 8 : 5),
                ),
                if (!dark)
                  BoxShadow(
                    color: AppTheme.accent.withValues(alpha: 0.06),
                    blurRadius: 12,
                    spreadRadius: -2,
                  ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        clipBehavior: clipBehavior,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [top, mid, bottom],
              ),
              border: Border.all(color: edge, width: borderWidth),
            ),
            child: Stack(
              children: [
                if (dark)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.white.withValues(alpha: 0.14),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                padding == null
                    ? child
                    : Padding(padding: padding!, child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft studio backdrop so glass blur has content underneath.
class StudioBackdrop extends StatelessWidget {
  const StudioBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeController>();
    final dark = AppTheme.palette.isDark;
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Transform.scale(
            scale: 1.08,
            child: Image.asset(
              AppTheme.loginBgAsset,
              key: ValueKey(AppTheme.loginBgAsset),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              alignment: const Alignment(0, -0.1),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? [
                      const Color(0xFF080A0E).withValues(alpha: 0.72),
                      const Color(0xFF06080C).withValues(alpha: 0.82),
                      const Color(0xFF040508).withValues(alpha: 0.9),
                    ]
                  : [
                      AppTheme.bgGradTop.withValues(alpha: 0.7),
                      AppTheme.bg.withValues(alpha: 0.76),
                      AppTheme.bgGradBottom.withValues(alpha: 0.86),
                    ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}
