import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/locale_controller.dart';
import '../models/effect_settings.dart';
import '../theme/app_theme.dart';
import 'effect_chrome.dart';

/// Decay time in seconds — mirrors the engine's T60 curve so the readout
/// matches what you actually hear.
double reverbDecaySeconds(double knob) => 0.55 + knob.clamp(0.0, 1.0) * 8.95;

String _roomName(double size) {
  if (size < 0.22) return 'ژووری بچووک';
  if (size < 0.45) return 'ستودیۆ';
  if (size < 0.68) return 'هۆڵ';
  if (size < 0.86) return 'مزگەوت';
  return 'کەنیسە / غار';
}

class ReverbParam {
  const ReverbParam({
    required this.key,
    required this.title,
    required this.icon,
    required this.help,
  });

  final String key;
  final String title;
  final IconData icon;
  final String help;
}

const _params = <ReverbParam>[
  ReverbParam(
    key: 'size',
    title: 'Size — قەبارەی شوێن',
    icon: Icons.open_in_full_rounded,
    help: 'قەبارەی ئەو شوێنە دیاری دەکات کە دەنگ تێیدا ڕەنگ دەداتەوە.\n'
        'نزم: ژووری بچووک، دەنگ نزیک و کورت.\n'
        'مامناوەند: هۆڵێکی ئاسایی، دەنگی سروشتی.\n'
        'بەرز: مزگەوت یان غار، دەنگ فراوان و قووڵ.',
  ),
  ReverbParam(
    key: 'mix',
    title: 'Mix — تێکەڵکردن',
    icon: Icons.tune_rounded,
    help: 'ڕێژەی تێکەڵبوونی دەنگی سەرەکی (Dry) و ڕێڤێرب (Wet).\n'
        '٠٪: تەنها دەنگی سەرەکی.\n'
        '٥٠٪: هاوسەنگی نێوان هەردووکیان.\n'
        '١٠٠٪: زۆرترین ڕێڤێرب.',
  ),
  ReverbParam(
    key: 'decay',
    title: 'Decay — ماوەی مانەوە',
    icon: Icons.timelapse_rounded,
    help: 'ماوەی بەردەوامبوونی ڕێڤێرب دوای کۆتاییهاتنی دەنگی سەرەکی.\n'
        'نزم: زوو کۆتایی دێت.\n'
        'مامناوەند: دەنگی سروشتی و هاوسەنگ.\n'
        'بەرز: درێژ، سینەمایی و قووڵ.',
  ),
];

/// Pro-R style reverb module: decay visualiser, labelled sliders with numeric
/// readouts, inline help and a live preview button.
class ReverbPanel extends StatelessWidget {
  const ReverbPanel({
    super.key,
    required this.settings,
    required this.onToggle,
    required this.onKnobChanged,
    required this.onGainChanged,
    required this.isPlaying,
    required this.canPreview,
    required this.onPreviewToggle,
    this.compact = false,
  });

  final EffectModuleSettings settings;
  final ValueChanged<bool> onToggle;
  final void Function(String key, double value) onKnobChanged;
  final ValueChanged<double> onGainChanged;
  final bool isPlaying;
  final bool canPreview;
  final VoidCallback onPreviewToggle;
  final bool compact;

  static Color get _color => AppTheme.reverb;

  double _k(String key, double fallback) => settings.knobs[key] ?? fallback;

  @override
  Widget build(BuildContext context) {
    final enabled = settings.enabled;
    final size = _k('size', 0.4);
    final mix = _k('mix', 0.25);
    final decay = _k('decay', 0.45);

    return LayoutBuilder(
      builder: (context, box) {
        final tight = compact || box.maxHeight < 280;
        final vizFlex = tight ? 2 : 3;
        final bodyFlex = tight ? 5 : 5;
        return EffectCardShell(
          color: _color,
          enabled: enabled,
          tintColor: const Color(0xFF1A1526),
          padding: EdgeInsets.fromLTRB(11, tight ? 8 : 10, 11, tight ? 6 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EffectPowerHeader(
                title: context.watch<LocaleController>().strings.reverb,
                icon: Icons.graphic_eq_rounded,
                color: _color,
                enabled: enabled,
                onToggle: onToggle,
                dense: tight,
                subtitle: _roomName(size),
              ),
              SizedBox(height: tight ? 5 : 8),
              Expanded(
                flex: vizFlex,
                child: _DecayDisplay(
                  size: size,
                  mix: mix,
                  decay: decay,
                  enabled: enabled,
                  compact: tight,
                ),
              ),
              SizedBox(height: tight ? 5 : 8),
              Expanded(
                flex: bodyFlex,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    children: [
                      for (final p in _params) ...[
                        ReverbSlider(
                          param: p,
                          value: _k(
                            p.key,
                            p.key == 'size'
                                ? 0.4
                                : p.key == 'mix'
                                    ? 0.25
                                    : 0.45,
                          ),
                          display: p.key == 'decay'
                              ? '${reverbDecaySeconds(decay).toStringAsFixed(2)} s'
                              : '${(_k(p.key, 0.4) * 100).round()} %',
                          dense: tight,
                          onChanged: (v) => onKnobChanged(p.key, v),
                        ),
                        SizedBox(height: tight ? 3 : 5),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(height: tight ? 3 : 5),
              EffectMiniFooter(
                color: _color,
                gainDb: settings.gainDb,
                onGainChanged: onGainChanged,
                isPlaying: isPlaying,
                canPreview: canPreview,
                onPreviewToggle: onPreviewToggle,
                dense: tight,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Animated decay envelope, like the response graph on studio reverb plugins.
class _DecayDisplay extends StatelessWidget {
  const _DecayDisplay({
    required this.size,
    required this.mix,
    required this.decay,
    required this.enabled,
    this.compact = false,
  });

  final double size;
  final double mix;
  final double decay;
  final bool enabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppTheme.well,
        border: Border.all(color: AppTheme.borderSoft),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: enabled ? 1 : 0.25),
                duration: AppTheme.anim,
                curve: AppTheme.curve,
                builder: (context, intensity, _) => CustomPaint(
                  painter: _DecayPainter(
                    size: size,
                    mix: mix,
                    decay: decay,
                    intensity: intensity,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 8,
              top: compact ? 4 : 6,
              child: Text(
                '${reverbDecaySeconds(decay).toStringAsFixed(2)}s  ·  '
                '${(mix * 100).round()}% wet',
                style: TextStyle(
                  color: AppTheme.reverb.withValues(alpha: 0.9),
                  fontSize: compact ? 9.5 : 10.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DecayPainter extends CustomPainter {
  _DecayPainter({
    required this.size,
    required this.mix,
    required this.decay,
    required this.intensity,
  }) : isDark = AppTheme.palette.isDark;

  final double size;
  final double mix;
  final double decay;
  final double intensity;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final w = canvasSize.width;
    final h = canvasSize.height;

    final grid = Paint()
      ..color = AppTheme.border.withValues(alpha: 0.35)
      ..strokeWidth = 0.7;
    for (var i = 1; i < 4; i++) {
      final y = h * i / 4;
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    for (var i = 1; i < 6; i++) {
      final x = w * i / 6;
      canvas.drawLine(Offset(x, 0), Offset(x, h), grid);
    }

    // Envelope: fast onset, then T60 exponential fall scaled to the canvas.
    final t60 = reverbDecaySeconds(decay);
    final visible = math.max(1.0, t60 * 1.02);
    final onset = 0.03 + size * 0.09;
    final peak = 0.18 + mix * 0.72;

    final path = Path()..moveTo(0, h);
    for (var px = 0; px <= w.toInt(); px++) {
      final t = (px / w) * visible;
      double amp;
      if (t < onset) {
        amp = peak * (t / onset);
      } else {
        amp = peak * math.exp(-6.9078 * (t - onset) / t60);
      }
      final y = h - amp * h * 0.86 * intensity;
      path.lineTo(px.toDouble(), y);
    }

    final fill = Path.from(path)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.reverb.withValues(alpha: 0.42 * intensity),
            AppTheme.reverb.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = AppTheme.reverb.withValues(alpha: 0.45 * intensity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppTheme.reverb.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    // Early reflection ticks — density follows room size.
    final tick = Paint()
      ..color = (isDark ? Colors.white : AppTheme.textPrimary)
          .withValues(alpha: 0.5 * intensity);
    final taps = 4 + (size * 6).round();
    for (var i = 0; i < taps; i++) {
      final t = onset * (0.25 + 0.75 * (i / taps)) * (1 + i * 0.35);
      final x = (t / visible) * w;
      if (x > w) break;
      final amp = peak * math.exp(-2.2 * (i / taps)) * 0.7;
      canvas.drawLine(
        Offset(x, h),
        Offset(x, h - amp * h * 0.7 * intensity),
        tick..strokeWidth = 1.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DecayPainter old) =>
      old.size != size ||
      old.mix != mix ||
      old.decay != decay ||
      old.intensity != intensity ||
      old.isDark != isDark;
}

/// Slim horizontal slider with icon, label, numeric readout and help tooltip.
class ReverbSlider extends StatelessWidget {
  const ReverbSlider({
    super.key,
    required this.param,
    required this.value,
    required this.display,
    required this.onChanged,
    this.dense = true,
  });

  final ReverbParam param;
  final double value;
  final String display;
  final ValueChanged<double> onChanged;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return EffectParamSlider(
      title: param.title,
      icon: param.icon,
      value: value,
      display: display,
      color: AppTheme.reverb,
      onChanged: onChanged,
      help: param.help,
      showSummary: false,
      dense: dense,
    );
  }
}
