import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

enum KnobCaption { below, trailing }

class RotaryKnob extends StatefulWidget {
  const RotaryKnob({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.size = 48,
    this.color,
    this.format,
    this.captionSide = KnobCaption.below,
    this.dense = false,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final double size;
  final Color? color;

  /// Formats the 0..1 value into a display string (default: percent).
  final String Function(double value)? format;

  /// Where the readout and label sit. [KnobCaption.trailing] keeps the knob
  /// height down, which is what the slim master strip needs.
  final KnobCaption captionSide;

  /// Smaller dial + clearer caption for mobile landscape cards.
  final bool dense;

  @override
  State<RotaryKnob> createState() => _RotaryKnobState();
}

class _RotaryKnobState extends State<RotaryKnob> {
  bool _dragging = false;

  Color get _color => widget.color ?? AppTheme.accent;

  @override
  Widget build(BuildContext context) {
    final dense = widget.dense;
    if (widget.captionSide == KnobCaption.trailing) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _dial(),
          SizedBox(width: dense ? 6 : 7),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.label,
                  style: TextStyle(
                    color: _dragging ? _color : AppTheme.textSecondary,
                    fontSize: dense ? 9.5 : 10,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppTheme.fontFamily,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                _readout(fontSize: dense ? 11 : 9.5),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _dial(),
        SizedBox(height: dense ? 3 : 4),
        _readout(fontSize: dense ? 11 : 10.5),
        SizedBox(height: dense ? 1 : 2),
        SizedBox(
          width: widget.size + (dense ? 16 : 8),
          child: Text(
            widget.label,
            style: TextStyle(
              color: _dragging ? _color : AppTheme.textSecondary,
              fontSize: dense ? 9 : 9.5,
              height: 1.15,
              fontWeight: FontWeight.w600,
              fontFamily: AppTheme.fontFamily,
            ),
            textAlign: TextAlign.center,
            maxLines: dense ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _readout({required double fontSize}) {
    return AnimatedDefaultTextStyle(
      duration: AppTheme.animFast,
      style: TextStyle(
        color: _dragging ? _color : _color.withValues(alpha: 0.85),
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.3,
        fontFeatures: const [FontFeature.tabularFigures()],
        shadows: _dragging
            ? [
                Shadow(
                  color: _color.withValues(alpha: 0.6),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      child: Text(
        widget.format?.call(widget.value) ?? '${(widget.value * 100).round()}%',
      ),
    );
  }

  Widget _dial() {
    return GestureDetector(
      onPanStart: (_) {
        HapticFeedback.selectionClick();
        setState(() => _dragging = true);
      },
      onPanEnd: (_) => setState(() => _dragging = false),
      onPanCancel: () => setState(() => _dragging = false),
      onPanUpdate: (details) {
        final delta = -details.delta.dy / 90;
        widget.onChanged((widget.value + delta).clamp(0.0, 1.0));
      },
      child: AnimatedScale(
        scale: _dragging ? 1.06 : 1.0,
        duration: AppTheme.animFast,
        curve: AppTheme.curve,
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          curve: AppTheme.curve,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: _dragging
                ? AppTheme.softGlow(_color, alpha: 0.55)
                : AppTheme.softGlow(_color, alpha: 0.22),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: widget.value),
            duration: AppTheme.animFast,
            curve: AppTheme.curve,
            builder: (context, animated, _) {
              return CustomPaint(
                size: Size(widget.size, widget.size),
                painter: _KnobPainter(
                  value: animated,
                  color: _color,
                  active: _dragging,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _KnobPainter extends CustomPainter {
  _KnobPainter({
    required this.value,
    required this.color,
    required this.active,
  }) : isDark = AppTheme.palette.isDark;

  final double value;
  final Color color;
  final bool active;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    // Outer bezel
    final dark = isDark;
    final bezel = Paint()
      ..shader = RadialGradient(
        colors: dark
            ? const [
                Color(0xFF3A4555),
                Color(0xFF1A212C),
                Color(0xFF0E131A),
              ]
            : const [
                Color(0xFFFFFBF5),
                Color(0xFFE4D8C8),
                Color(0xFFC9BBA8),
              ],
        stops: const [0.0, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bezel);

    // Track (dim arc)
    const start = -2.45;
    const sweep = 4.9;
    final track = Paint()
      ..color = dark ? const Color(0xFF2A3442) : const Color(0xFFC4B5A0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 2.5),
      start,
      sweep,
      false,
      track,
    );

    // Active glow arc
    final glow = Paint()
      ..color = color.withValues(alpha: active ? 0.55 : 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 2.5),
      start,
      sweep * value,
      false,
      glow,
    );

    final ring = Paint()
      ..shader = SweepGradient(
        startAngle: start,
        endAngle: start + sweep,
        colors: [
          color.withValues(alpha: 0.4),
          color,
          color.withValues(alpha: 0.9),
        ],
        transform: GradientRotation(start),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 2.5),
      start,
      sweep * value,
      false,
      ring,
    );

    // Inner metal disc
    final innerR = radius - 8;
    final metal = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        colors: dark
            ? const [
                Color(0xFF4A5568),
                Color(0xFF2A3340),
                Color(0xFF151B24),
              ]
            : const [
                Color(0xFFFFFDF9),
                Color(0xFFEDE3D4),
                Color(0xFFD2C4B0),
              ],
      ).createShader(Rect.fromCircle(center: center, radius: innerR));
    canvas.drawCircle(center, innerR, metal);

    // Specular highlight
    canvas.drawCircle(
      center.translate(-innerR * 0.25, -innerR * 0.28),
      innerR * 0.22,
      Paint()..color = Colors.white.withValues(alpha: dark ? 0.12 : 0.45),
    );

    // Indicator notch
    final angle = start + sweep * value;
    final indicator = Offset(
      center.dx + math.cos(angle) * (innerR - 5),
      center.dy + math.sin(angle) * (innerR - 5),
    );
    final notch = dark ? Colors.white : AppTheme.textPrimary;
    canvas.drawCircle(
      indicator,
      3.2,
      Paint()
        ..color = notch
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1),
    );
    canvas.drawCircle(indicator, 2.4, Paint()..color = notch);

    // Center gem
    canvas.drawCircle(
      center,
      4.5,
      Paint()..color = color.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      center,
      2.2,
      Paint()..color = notch.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _KnobPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.color != color ||
      oldDelegate.active != active ||
      oldDelegate.isDark != isDark;
}

class VerticalDbFader extends StatefulWidget {
  const VerticalDbFader({
    super.key,
    required this.valueDb,
    required this.onChanged,
    required this.color,
    this.minDb = -48,
    this.maxDb = 12,
    this.dense = false,
    this.scaleMarks,
  });

  final double valueDb;
  final ValueChanged<double> onChanged;
  final Color color;
  final double minDb;
  final double maxDb;
  final bool dense;

  /// dB labels along the track. Mixer-style 0…−60 if omitted for that range.
  final List<double>? scaleMarks;

  @override
  State<VerticalDbFader> createState() => _VerticalDbFaderState();
}

class _VerticalDbFaderState extends State<VerticalDbFader> {
  bool _dragging = false;

  static const _pad = 8.0;

  double get _t =>
      ((widget.valueDb - widget.minDb) / (widget.maxDb - widget.minDb)).clamp(
        0.0,
        1.0,
      );

  List<double> get _marks {
    if (widget.scaleMarks != null) return widget.scaleMarks!;
    if (widget.maxDb == 0 && widget.minDb == -60) {
      return const [0, -5, -10, -15, -20, -30, -35, -45, -60];
    }
    final marks = <double>[];
    final span = widget.maxDb - widget.minDb;
    final step = span <= 24 ? 4.0 : (span <= 40 ? 6.0 : 12.0);
    for (var v = widget.maxDb; v >= widget.minDb - 0.01; v -= step) {
      marks.add(v);
    }
    if (marks.last != widget.minDb) marks.add(widget.minDb);
    return marks;
  }

  void _setFromLocalY(double localY, double height) {
    final usable = (height - _pad * 2).clamp(1.0, height);
    final t = (1.0 - ((localY - _pad) / usable)).clamp(0.0, 1.0);
    widget.onChanged(widget.minDb + (widget.maxDb - widget.minDb) * t);
  }

  static String fmt(double db) {
    final n = db.round();
    if (n > 0) return '+$n';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (d) {
              HapticFeedback.selectionClick();
              setState(() => _dragging = true);
              _setFromLocalY(d.localPosition.dy, h);
            },
            onVerticalDragUpdate: (d) => _setFromLocalY(d.localPosition.dy, h),
            onVerticalDragEnd: (_) => setState(() => _dragging = false),
            onVerticalDragCancel: () => setState(() => _dragging = false),
            onTapDown: (d) => _setFromLocalY(d.localPosition.dy, h),
            child: CustomPaint(
              size: Size(constraints.maxWidth, h),
              painter: _FaderPainter(
                t: _t,
                color: widget.color,
                active: _dragging,
                dense: widget.dense,
                marks: _marks,
                minDb: widget.minDb,
                maxDb: widget.maxDb,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FaderPainter extends CustomPainter {
  _FaderPainter({
    required this.t,
    required this.color,
    required this.active,
    required this.marks,
    required this.minDb,
    required this.maxDb,
    this.dense = false,
  }) : isDark = AppTheme.palette.isDark;

  final double t;
  final Color color;
  final bool active;
  final List<double> marks;
  final double minDb;
  final double maxDb;
  final bool dense;
  final bool isDark;

  static const _pad = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final trackW = dense ? 6.0 : 8.0;
    final cx = size.width - 11 - trackW / 2;
    final top = _pad;
    final bot = size.height - _pad;
    final trackH = (bot - top).clamp(1.0, size.height);

    final trackRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, size.height / 2),
        width: trackW,
        height: trackH,
      ),
      Radius.circular(dense ? 3 : 4),
    );
    canvas.drawRRect(trackRect, Paint()..color = AppTheme.trough);

    final span = (maxDb - minDb).abs() < 1e-6 ? 1.0 : (maxDb - minDb);
    for (final db in marks) {
      final u = ((db - minDb) / span).clamp(0.0, 1.0);
      final y = bot - trackH * u;
      final current = (t - u).abs() < 0.035;
      final tp = TextPainter(
        text: TextSpan(
          text: _VerticalDbFaderState.fmt(db),
          style: TextStyle(
            color: current ? color : AppTheme.textMuted,
            fontSize: dense ? 7.5 : 8.5,
            fontWeight: current ? FontWeight.w800 : FontWeight.w600,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(2, (y - tp.height / 2).clamp(0.0, size.height - tp.height)),
      );
      final tick = Paint()
        ..color = current ? color : AppTheme.border
        ..strokeWidth = current ? 1.4 : 1;
      canvas.drawLine(
        Offset(cx - trackW / 2 - 4, y),
        Offset(cx - trackW / 2 - 1, y),
        tick,
      );
    }

    final fillTop = bot - trackH * t;
    final fillRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(cx - trackW / 2, fillTop, cx + trackW / 2, bot),
      Radius.circular(dense ? 3 : 4),
    );
    canvas.drawRRect(
      fillRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            color.withValues(alpha: 0.3),
            color.withValues(alpha: 0.95),
          ],
        ).createShader(fillRect.outerRect),
    );

    if (active) {
      canvas.drawRRect(
        fillRect,
        Paint()
          ..color = color.withValues(alpha: 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }

    final thumbY = fillTop;
    final thumbR = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, thumbY),
        width: dense ? 16 : 20,
        height: dense ? 11 : 14,
      ),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      thumbR,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [
                  Color(0xFFF2F6FA),
                  Color(0xFF9AA8B8),
                  Color(0xFF5C6B7A),
                ]
              : const [
                  Color(0xFFFFFBF5),
                  Color(0xFFE8DDCF),
                  Color(0xFFC9BBA8),
                ],
        ).createShader(thumbR.outerRect),
    );
    canvas.drawRRect(
      thumbR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.4)
            : AppTheme.border,
    );
    final grip = Paint()
      ..color = isDark ? const Color(0xFF4A5564) : AppTheme.textMuted
      ..strokeWidth = 1;
    for (var i = -1; i <= 1; i++) {
      canvas.drawLine(
        Offset(cx - 5, thumbY + i * 2.8),
        Offset(cx + 5, thumbY + i * 2.8),
        grip,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FaderPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.color != color ||
      oldDelegate.active != active ||
      oldDelegate.dense != dense ||
      oldDelegate.minDb != minDb ||
      oldDelegate.maxDb != maxDb ||
      oldDelegate.isDark != isDark;
}
