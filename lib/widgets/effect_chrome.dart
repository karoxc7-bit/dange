import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'glass_panel.dart';

/// Shared frosted-glass card chrome for every effect module.
class EffectCardShell extends StatelessWidget {
  const EffectCardShell({
    super.key,
    required this.color,
    required this.enabled,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 10),
    this.tintColor,
  });

  final Color color;
  final bool enabled;
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Optional warm/cool base tint (e.g. brown for noise, purple for reverb).
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final tint = tintColor ?? color;
    final dark = AppTheme.palette.isDark;
    return AnimatedOpacity(
      duration: AppTheme.anim,
      curve: AppTheme.curve,
      opacity: enabled ? 1.0 : 0.62,
      child: GlassPanel(
        borderRadius: 16,
        blurSigma: 20,
        // Light mode stays cream like settings; color lives on strip/icons.
        tint: dark ? tint : null,
        borderColor: enabled
            ? (dark
                  ? color.withValues(alpha: 0.55)
                  : AppTheme.glassBorder)
            : AppTheme.glassBorder,
        borderWidth: enabled && dark ? 1.35 : 1,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AnimatedContainer(
                duration: AppTheme.anim,
                height: 3,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color.withValues(alpha: 0.08),
                      color.withValues(alpha: enabled ? 0.95 : 0.25),
                      color.withValues(alpha: 0.08),
                    ],
                  ),
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// Compact title row: accent icon, Kurdish title, optional subtitle, power.
class EffectPowerHeader extends StatelessWidget {
  const EffectPowerHeader({
    super.key,
    required this.title,
    required this.color,
    required this.enabled,
    required this.onToggle,
    this.icon = Icons.graphic_eq_rounded,
    this.subtitle,
    this.dense = false,
    this.trailing,
  });

  final String title;
  final Color color;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final IconData icon;
  final String? subtitle;
  final bool dense;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AnimatedContainer(
          duration: AppTheme.animFast,
          width: dense ? 26 : 30,
          height: dense ? 26 : 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            color: color.withValues(alpha: enabled ? 0.2 : 0.08),
            border: Border.all(
              color: color.withValues(alpha: enabled ? 0.55 : 0.25),
            ),
            boxShadow: enabled ? AppTheme.softGlow(color, alpha: 0.22) : null,
          ),
          child: Icon(icon, size: dense ? 14 : 15, color: color),
        ),
        SizedBox(width: dense ? 7 : 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: dense ? 12 : 13,
                  fontFamily: AppTheme.fontFamily,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null && subtitle!.isNotEmpty && !dense)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    subtitle!,
                    style: TextStyle(
                      color: color.withValues(alpha: 0.85),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: AppTheme.fontFamily,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) ...[trailing!, const SizedBox(width: 4)],
        _PowerBtn(
          enabled: enabled,
          color: color,
          onTap: () => onToggle(!enabled),
        ),
      ],
    );
  }
}

class _PowerBtn extends StatelessWidget {
  const _PowerBtn({
    required this.enabled,
    required this.color,
    required this.onTap,
  });

  final bool enabled;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: enabled ? 'کوژاندنەوە' : 'هەڵکردن',
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: enabled ? color.withValues(alpha: 0.16) : Colors.transparent,
            border: Border.all(
              color: enabled ? color.withValues(alpha: 0.5) : AppTheme.border,
            ),
          ),
          child: Icon(
            Icons.power_settings_new_rounded,
            size: 14,
            color: enabled ? color : AppTheme.textMuted,
          ),
        ),
      ),
    );
  }
}

/// Unified horizontal parameter slider used by Noise and Reverb.
class EffectParamSlider extends StatefulWidget {
  const EffectParamSlider({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.display,
    required this.color,
    required this.onChanged,
    this.help,
    this.summary,
    this.showSummary = true,
    this.automated = false,
    this.dense = true,
  });

  final String title;
  final IconData icon;
  final double value;
  final String display;
  final Color color;
  final ValueChanged<double>? onChanged;
  final String? help;
  final String? summary;
  final bool showSummary;
  final bool automated;
  final bool dense;

  @override
  State<EffectParamSlider> createState() => _EffectParamSliderState();
}

class _EffectParamSliderState extends State<EffectParamSlider> {
  bool _dragging = false;
  bool _showHelp = false;

  void _setFromX(double localX, double width) {
    widget.onChanged?.call((localX / width).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.automated ? AppTheme.accent : widget.color;
    final active = _dragging && !widget.automated;
    final dense = widget.dense;
    final locked = widget.onChanged == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              widget.icon,
              size: dense ? 12.5 : 14,
              color: active ? color : AppTheme.textSecondary,
            ),
            SizedBox(width: dense ? 5 : 6),
            Expanded(
              child: Text(
                widget.title,
                style: TextStyle(
                  color: active ? color : AppTheme.textSecondary,
                  fontSize: dense ? 10.5 : 11.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: AppTheme.fontFamily,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.automated)
              Padding(
                padding: const EdgeInsets.only(left: 2, right: 4),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: dense ? 10 : 12,
                  color: AppTheme.accent,
                ),
              ),
            if (widget.help != null) ...[
              GestureDetector(
                onTap: () => setState(() => _showHelp = !_showHelp),
                child: Tooltip(
                  message: widget.help!,
                  preferBelow: false,
                  child: Icon(
                    Icons.help_outline_rounded,
                    size: dense ? 12 : 14,
                    color: _showHelp ? color : AppTheme.textMuted,
                  ),
                ),
              ),
              SizedBox(width: dense ? 5 : 6),
            ],
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: dense ? 5 : 6,
                vertical: dense ? 1.5 : 2,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: color.withValues(alpha: active ? 0.22 : 0.1),
                border: Border.all(
                  color: color.withValues(alpha: active ? 0.55 : 0.25),
                ),
              ),
              child: Text(
                widget.display,
                style: TextStyle(
                  color: color,
                  fontSize: dense ? 10 : 11,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
            ),
          ],
        ),
        if (widget.showSummary &&
            widget.summary != null &&
            widget.summary!.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(
              left: dense ? 17 : 20,
              top: 1,
              bottom: dense ? 2 : 3,
            ),
            child: Text(
              widget.summary!,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: dense ? 8.8 : 10,
                fontWeight: FontWeight.w500,
                fontFamily: AppTheme.fontFamily,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          )
        else
          SizedBox(height: dense ? 3 : 4),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: locked
                  ? null
                  : (d) {
                      HapticFeedback.selectionClick();
                      setState(() => _dragging = true);
                      _setFromX(d.localPosition.dx, w);
                    },
              onHorizontalDragUpdate: locked
                  ? null
                  : (d) => _setFromX(d.localPosition.dx, w),
              onHorizontalDragEnd: locked
                  ? null
                  : (_) => setState(() => _dragging = false),
              onHorizontalDragCancel: locked
                  ? null
                  : () => setState(() => _dragging = false),
              onTapDown: locked ? null : (d) => _setFromX(d.localPosition.dx, w),
              child: SizedBox(
                height: dense ? 18 : 22,
                child: CustomPaint(
                  painter: EffectSliderPainter(
                    value: widget.value.clamp(0.0, 1.0),
                    color: color,
                    active: active,
                    locked: locked,
                  ),
                ),
              ),
            );
          },
        ),
        if (widget.help != null)
          AnimatedCrossFade(
            duration: AppTheme.animFast,
            crossFadeState: _showHelp
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.only(top: 3, bottom: 2),
              child: Text(
                widget.help!,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 10,
                  height: 1.45,
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
            ),
            secondChild: const SizedBox(width: double.infinity),
          ),
      ],
    );
  }
}

class EffectSliderPainter extends CustomPainter {
  EffectSliderPainter({
    required this.value,
    required this.color,
    required this.active,
    this.locked = false,
  }) : isDark = AppTheme.palette.isDark;

  final double value;
  final Color color;
  final bool active;
  final bool locked;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final trackH = active ? 5.5 : 4.5;
    final thumbR = active ? 6.5 : 5.5;
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, cy - trackH / 2, size.width, trackH),
      const Radius.circular(3),
    );
    canvas.drawRRect(track, Paint()..color = AppTheme.trough);
    canvas.drawRRect(
      track,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppTheme.borderSoft,
    );

    final fillW = size.width * value;
    if (fillW > 1) {
      final fill = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, cy - trackH / 2, fillW, trackH),
        const Radius.circular(3),
      );
      canvas.drawRRect(
        fill,
        Paint()
          ..shader = LinearGradient(
            colors: [
              color.withValues(alpha: locked ? 0.28 : 0.45),
              color.withValues(alpha: locked ? 0.65 : 1),
            ],
          ).createShader(fill.outerRect),
      );
      if (active) {
        canvas.drawRRect(
          fill,
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
    }

    final cx = fillW.clamp(thumbR, size.width - thumbR);
    canvas.drawCircle(
      Offset(cx, cy),
      thumbR + 1.5,
      Paint()
        ..color = color.withValues(alpha: active ? 0.35 : 0.15)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, active ? 5 : 3),
    );
    canvas.drawCircle(
      Offset(cx, cy),
      thumbR,
      Paint()
        ..color = isDark ? Colors.white : AppTheme.surface,
    );
    canvas.drawCircle(
      Offset(cx, cy),
      thumbR - 2.2,
      Paint()..color = color.withValues(alpha: locked ? 0.55 : 0.95),
    );
  }

  @override
  bool shouldRepaint(covariant EffectSliderPainter old) =>
      old.value != value ||
      old.color != color ||
      old.active != active ||
      old.locked != locked ||
      old.isDark != isDark;
}

/// Compact action chip used in footers and tight toolbars.
class EffectPillButton extends StatelessWidget {
  const EffectPillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.active = false,
    this.enabled = true,
    this.dense = false,
    this.iconOnly = false,
    this.tooltip,
    this.onTap,
    this.onTapDown,
    this.onTapUp,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool active;
  final bool enabled;
  final bool dense;
  final bool iconOnly;
  final String? tooltip;
  final VoidCallback? onTap;
  final VoidCallback? onTapDown;
  final VoidCallback? onTapUp;

  @override
  Widget build(BuildContext context) {
    final body = GestureDetector(
      onTap: enabled ? onTap : null,
      onTapDown: enabled && onTapDown != null ? (_) => onTapDown!() : null,
      onTapUp: enabled && onTapUp != null ? (_) => onTapUp!() : null,
      onTapCancel: enabled ? onTapUp : null,
      child: AnimatedContainer(
        duration: AppTheme.animFast,
        width: iconOnly ? (dense ? 30 : 34) : null,
        height: iconOnly ? (dense ? 26 : 30) : null,
        padding: iconOnly
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                horizontal: dense ? 8 : 10,
                vertical: dense ? 5 : 6,
              ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(iconOnly ? 8 : 20),
          color: active
              ? color.withValues(alpha: 0.22)
              : AppTheme.bg.withValues(alpha: 0.55),
          border: Border.all(
            color: active
                ? color.withValues(alpha: 0.65)
                : AppTheme.border.withValues(alpha: 0.9),
          ),
          boxShadow: active ? AppTheme.softGlow(color, alpha: 0.22) : null,
        ),
        child: iconOnly
            ? Icon(
                icon,
                size: dense ? 14 : 15,
                color: enabled
                    ? (active ? color : AppTheme.textSecondary)
                    : AppTheme.textMuted,
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: dense ? 13 : 14,
                    color: enabled
                        ? (active ? color : AppTheme.textSecondary)
                        : AppTheme.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: TextStyle(
                      color: enabled
                          ? (active ? color : AppTheme.textSecondary)
                          : AppTheme.textMuted,
                      fontSize: dense ? 10 : 11,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppTheme.fontFamily,
                    ),
                  ),
                ],
              ),
      ),
    );
    final tip = tooltip ?? label;
    return Tooltip(message: tip, child: body);
  }
}

/// Shared footer: preview (+ optional A/B) and a slim output gain control.
class EffectMiniFooter extends StatelessWidget {
  const EffectMiniFooter({
    super.key,
    required this.color,
    required this.gainDb,
    required this.onGainChanged,
    required this.isPlaying,
    required this.canPreview,
    required this.onPreviewToggle,
    this.bypassed,
    this.onBypassChanged,
    this.minDb = -24,
    this.maxDb = 18,
    this.dense = false,
  });

  final Color color;
  final double gainDb;
  final ValueChanged<double> onGainChanged;
  final bool isPlaying;
  final bool canPreview;
  final VoidCallback onPreviewToggle;
  final bool? bypassed;
  final ValueChanged<bool>? onBypassChanged;
  final double minDb;
  final double maxDb;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = ((gainDb - minDb) / (maxDb - minDb)).clamp(0.0, 1.0);
    return Row(
      children: [
        EffectPillButton(
          icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          label: 'پێشبینین',
          color: color,
          active: isPlaying,
          enabled: canPreview,
          dense: dense,
          onTap: canPreview ? onPreviewToggle : null,
          tooltip: canPreview
              ? 'گوێگرتنی ڕاستەوخۆ لە گۆڕانکارییەکان'
              : 'سەرەتا فایلێک بهێنە',
        ),
        if (bypassed != null && onBypassChanged != null) ...[
          const SizedBox(width: 6),
          EffectPillButton(
            icon: Icons.compare_arrows_rounded,
            label: 'A/B',
            color: AppTheme.accent,
            active: bypassed!,
            enabled: canPreview,
            dense: dense,
            onTapDown: canPreview ? () => onBypassChanged!(true) : null,
            onTapUp: canPreview ? () => onBypassChanged!(false) : null,
            tooltip: 'دەست لەسەر دابنێ: دەنگی ئەسڵی',
          ),
        ],
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'دەرچوون',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: dense ? 9 : 10,
                      fontWeight: FontWeight.w600,
                      fontFamily: AppTheme.fontFamily,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${gainDb >= 0 ? '+' : ''}${gainDb.toStringAsFixed(1)} dB',
                    style: TextStyle(
                      color: color,
                      fontSize: dense ? 9 : 10,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontFamily: AppTheme.fontFamily,
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: dense ? 18 : 22,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: RoundSliderThumbShape(
                      enabledThumbRadius: dense ? 5 : 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 10,
                    ),
                    activeTrackColor: color,
                    inactiveTrackColor: AppTheme.borderSoft,
                    thumbColor: color,
                    overlayColor: color.withValues(alpha: 0.15),
                  ),
                  child: Slider(
                    value: t,
                    onChanged: (v) =>
                        onGainChanged(minDb + v * (maxDb - minDb)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
