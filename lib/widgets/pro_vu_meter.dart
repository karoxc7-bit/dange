import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';

/// Professional 60fps VU meters driven by a dense amplitude envelope.
/// Ballistics run locally so the whole editor does not rebuild every frame.
class ProVuMeter extends StatefulWidget {
  const ProVuMeter({
    super.key,
    required this.envelope,
    required this.duration,
    required this.isPlaying,
    required this.getPosition,
    this.volume = 1.0,
    this.width = 22,
    this.vertical = true,
    this.showLabels = false,
  });

  /// Dense RMS/peak envelope (ideally ~100 samples/sec of audio).
  final List<double> envelope;
  final Duration duration;
  final bool isPlaying;
  final Duration Function() getPosition;
  final double volume;
  final double width;
  final bool vertical;
  final bool showLabels;

  @override
  State<ProVuMeter> createState() => _ProVuMeterState();
}

class _ProVuMeterState extends State<ProVuMeter>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  double _left = 0;
  double _right = 0;
  double _peakL = 0;
  double _peakR = 0;
  int _peakHoldMsL = 0;
  int _peakHoldMsR = 0;
  Duration _lastTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (widget.isPlaying) _ticker!.start();
  }

  @override
  void didUpdateWidget(ProVuMeter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !(_ticker?.isActive ?? false)) {
      _lastTick = Duration.zero;
      _ticker?.start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dtMs = _lastTick == Duration.zero
        ? 16.0
        : (elapsed - _lastTick).inMicroseconds / 1000.0;
    _lastTick = elapsed;
    final dt = (dtMs / 16.0).clamp(0.5, 2.5);

    if (!widget.isPlaying ||
        widget.envelope.isEmpty ||
        widget.duration.inMilliseconds <= 0) {
      _left = _ballistics(_left, 0, dt);
      _right = _ballistics(_right, 0, dt);
      _decayPeaks(dtMs);
      final idle = _left < 0.012 &&
          _right < 0.012 &&
          _peakL < 0.012 &&
          _peakR < 0.012;
      if (idle) {
        _left = 0;
        _right = 0;
        _peakL = 0;
        _peakR = 0;
        _ticker?.stop();
      }
      if (mounted) setState(() {});
      return;
    }

    final pos = widget.getPosition();
    final raw = _sampleEnvelope(pos);
    final vol = widget.volume.clamp(0.2, 1.5);
    final level = (raw * vol).clamp(0.0, 1.0);

    // Light stereo decorrelation — still driven by same amplitude.
    final t = pos.inMilliseconds / 1000.0;
    final wobble = 0.045 * math.sin(t * 41);
    final targetL = (level * (1 + wobble)).clamp(0.0, 1.0);
    final targetR = (level * (1 - wobble * 0.65)).clamp(0.0, 1.0);

    _left = _ballistics(_left, targetL, dt);
    _right = _ballistics(_right, targetR, dt);

    if (_left > _peakL) {
      _peakL = _left;
      _peakHoldMsL = 650;
    }
    if (_right > _peakR) {
      _peakR = _right;
      _peakHoldMsR = 650;
    }
    _decayPeaks(dtMs);

    if (mounted) setState(() {});
  }

  void _decayPeaks(double dtMs) {
    _peakHoldMsL -= dtMs.round();
    _peakHoldMsR -= dtMs.round();
    if (_peakHoldMsL <= 0) {
      _peakL = math.max(_left, _peakL - 0.012 * (dtMs / 16));
    }
    if (_peakHoldMsR <= 0) {
      _peakR = math.max(_right, _peakR - 0.012 * (dtMs / 16));
    }
  }

  /// Fast attack / musical release (DAW-style).
  double _ballistics(double prev, double next, double dt) {
    final atk = 1 - math.pow(1 - 0.78, dt).toDouble();
    final rel = 1 - math.pow(1 - 0.22, dt).toDouble();
    final c = next >= prev ? atk : rel;
    return prev + (next - prev) * c;
  }

  double _sampleEnvelope(Duration pos) {
    final env = widget.envelope;
    final durMs = widget.duration.inMilliseconds;
    if (env.isEmpty || durMs <= 0) return 0;
    final t = (pos.inMilliseconds / durMs).clamp(0.0, 1.0);
    final exact = t * (env.length - 1);
    final i0 = exact.floor().clamp(0, env.length - 1);
    final i1 = math.min(env.length - 1, i0 + 1);
    final f = exact - i0;
    return env[i0] * (1 - f) + env[i1] * f;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.vertical) {
      return SizedBox(
        width: widget.width,
        child: Column(
          children: [
            Expanded(
              child: _VuBar(
                level: _left,
                peak: _peakL,
                vertical: true,
              ),
            ),
            const SizedBox(height: 3),
            Expanded(
              child: _VuBar(
                level: _right,
                peak: _peakR,
                vertical: true,
              ),
            ),
            if (widget.showLabels) ...[
              const SizedBox(height: 2),
              Text('L', style: TextStyle(fontSize: 8, color: AppTheme.textMuted)),
            ],
          ],
        ),
      );
    }

    return SizedBox(
      height: widget.width,
      child: Row(
        children: [
          Expanded(child: _VuBar(level: _left, peak: _peakL, vertical: false)),
          const SizedBox(width: 4),
          Expanded(child: _VuBar(level: _right, peak: _peakR, vertical: false)),
        ],
      ),
    );
  }
}

class _VuBar extends StatelessWidget {
  const _VuBar({
    required this.level,
    required this.peak,
    required this.vertical,
  });

  final double level;
  final double peak;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _VuPainter(level: level, peak: peak, vertical: vertical),
      child: const SizedBox.expand(),
    );
  }
}

class _VuPainter extends CustomPainter {
  _VuPainter({
    required this.level,
    required this.peak,
    required this.vertical,
  }) : isDark = AppTheme.palette.isDark;

  final double level;
  final double peak;
  final bool vertical;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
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

    final ledCount = vertical ? 16 : 20;
    final gap = 1.5;
    final fill = level.clamp(0.0, 1.0);
    final peakT = peak.clamp(0.0, 1.0);

    for (var i = 0; i < ledCount; i++) {
      final lit = (i + 1) / ledCount <= fill + 0.001;
      final t = (i + 0.5) / ledCount;
      Color color;
      if (t > 0.88) {
        color = AppTheme.danger;
      } else if (t > 0.72) {
        color = AppTheme.warning;
      } else if (t > 0.4) {
        color = AppTheme.waveform;
      } else {
        color = AppTheme.success;
      }

      late Rect rect;
      if (vertical) {
        final h = (size.height - gap * (ledCount - 1)) / ledCount;
        final y = size.height - (i + 1) * h - i * gap;
        rect = Rect.fromLTWH(2, y, size.width - 4, h);
      } else {
        final w = (size.width - gap * (ledCount - 1)) / ledCount;
        final x = i * (w + gap);
        rect = Rect.fromLTWH(x, 2, w, size.height - 4);
      }

      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.2)),
        Paint()
          ..color = lit
              ? color.withValues(alpha: 0.95)
              : color.withValues(alpha: 0.12),
      );
      if (lit) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(1.2)),
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        );
      }
    }

    // Peak hold marker
    if (peakT > 0.02) {
      final paint = Paint()
        ..color = AppTheme.playhead.withValues(alpha: 0.9);
      if (vertical) {
        final y = size.height * (1 - peakT);
        canvas.drawRect(Rect.fromLTWH(1, y - 1, size.width - 2, 2), paint);
      } else {
        final x = size.width * peakT;
        canvas.drawRect(Rect.fromLTWH(x - 1, 1, 2, size.height - 2), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VuPainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.peak != peak ||
      oldDelegate.vertical != vertical ||
      oldDelegate.isDark != isDark;
}

/// Samples envelope for waveform playhead energy (stateless helper).
double sampleAudioEnvelope(
  List<double> envelope,
  Duration position,
  Duration duration,
) {
  if (envelope.isEmpty || duration.inMilliseconds <= 0) return 0;
  final t = (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  final exact = t * (envelope.length - 1);
  final i0 = exact.floor().clamp(0, envelope.length - 1);
  final i1 = math.min(envelope.length - 1, i0 + 1);
  final f = exact - i0;
  return envelope[i0] * (1 - f) + envelope[i1] * f;
}
