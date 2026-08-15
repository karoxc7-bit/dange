import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../controllers/locale_controller.dart';
import '../controllers/theme_controller.dart';
import '../theme/app_theme.dart';

/// Compact sun / moon control used on login + settings.
class ThemeModeToggle extends StatelessWidget {
  const ThemeModeToggle({
    super.key,
    this.compact = false,
    this.showLabel = true,
    this.frosted = false,
  });

  final bool compact;
  final bool showLabel;

  /// When true, matches login language chip glass (radius 10 + same fill).
  final bool frosted;

  static const _loginRadius = 10.0;

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final t = context.watch<LocaleController>().strings;
    final isDark = theme.isDark;
    final fill = frosted ? AppTheme.loginGlassFill : AppTheme.glassFill;
    final border = frosted ? AppTheme.loginGlassBorder : AppTheme.glassBorder;
    final fg = frosted ? const Color(0xFFFFF8F0) : AppTheme.textPrimary;
    final radius = frosted ? _loginRadius : 6.0;

    final body = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          theme.toggle();
        },
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          height: frosted ? 36 : null,
          padding: frosted
              ? const EdgeInsets.symmetric(horizontal: 10)
              : EdgeInsets.symmetric(
                  horizontal: compact ? 8 : 10,
                  vertical: compact ? 6 : 8,
                ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: frosted
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [
                            AppTheme.loginGlassFill,
                            AppTheme.loginGlassFill.withValues(alpha: 0.3),
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.14),
                            Colors.white.withValues(alpha: 0.04),
                          ],
                  )
                : null,
            color: frosted ? null : fill,
            border: Border.all(
              color: frosted
                  ? Colors.white.withValues(alpha: isDark ? 0.35 : 0.38)
                  : border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                size: frosted ? 17 : (compact ? 15 : 17),
                color: frosted ? const Color(0xFFF0D78A) : AppTheme.accent,
              ),
              if (showLabel) ...[
                const SizedBox(width: 6),
                Text(
                  isDark ? t.themeDark : t.themeLight,
                  style: TextStyle(
                    color: fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (!frosted) return body;

    return ClipRRect(
      borderRadius: BorderRadius.circular(_loginRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: isDark ? 12 : 8,
          sigmaY: isDark ? 12 : 8,
        ),
        child: body,
      ),
    );
  }
}
