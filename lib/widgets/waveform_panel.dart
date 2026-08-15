import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'glass_panel.dart';
import 'pro_vu_meter.dart';

class WaveformPanel extends StatefulWidget {
  const WaveformPanel({
    super.key,
    required this.peaks,
    required this.envelope,
    required this.progress,
    required this.fileName,
    required this.position,
    required this.duration,
    required this.onSeek,
    required this.isPlaying,
    required this.getLivePosition,
    this.volume = 1.0,
    this.compact = false,
    this.showTimeAndMeter = true,
    this.showZoomControls = true,
    this.zoom = 1.0,
    this.onZoomChanged,
  });

  final List<double> peaks;
  final List<double> envelope;
  final double progress;
  final String? fileName;
  final Duration position;
  final Duration duration;
  final ValueChanged<double> onSeek;
  final bool isPlaying;
  final Duration Function() getLivePosition;
  final double volume;
  final bool compact;

  /// When false, time and VU live on the top bar instead.
  final bool showTimeAndMeter;

  /// When false, 1× / zoom buttons live on the top bar instead.
  final bool showZoomControls;

  /// External zoom factor (1 = full track). Used when [onZoomChanged] is set.
  final double zoom;
  final ValueChanged<double>? onZoomChanged;

  @override
  State<WaveformPanel> createState() => _WaveformPanelState();
}

class _WaveformPanelState extends State<WaveformPanel> {
  /// 1 = full track, higher = zoomed in (waveform looks longer).
  /// Used only when the parent does not drive zoom via [WaveformPanel.onZoomChanged].
  double _localZoom = 1.0;

  /// Start of visible window as 0..1 of total duration.
  double _viewStart = 0.0;

  bool _followPlayhead = true;
  bool _panning = false;
  double _zoomAtScaleStart = 1.0;

  static const _minZoom = 1.0;
  static const _maxZoom = 48.0;

  bool get _externalZoom => widget.onZoomChanged != null;
  double get _zoom => _externalZoom ? widget.zoom : _localZoom;

  double get _viewWidth => (1.0 / _zoom).clamp(0.02, 1.0);

  void _clampView() {
    final maxStart = math.max(0.0, 1.0 - _viewWidth);
    _viewStart = _viewStart.clamp(0.0, maxStart);
  }

  void _setZoom(double next, {double? anchorProgress}) {
    final anchor = (anchorProgress ?? _visibleCenter()).clamp(0.0, 1.0);
    final oldWidth = _viewWidth;
    final clamped = next.clamp(_minZoom, _maxZoom);
    if (_externalZoom) {
      widget.onZoomChanged!(clamped);
    } else {
      _localZoom = clamped;
    }
    final newWidth = (1.0 / clamped).clamp(0.02, 1.0);
    // Keep anchor under the same screen point.
    final rel = oldWidth <= 1e-9 ? 0.5 : ((anchor - _viewStart) / oldWidth);
    _viewStart = anchor - rel * newWidth;
    _clampView();
    if (!_externalZoom) setState(() {});
  }

  double _visibleCenter() => _viewStart + _viewWidth * 0.5;

  void _zoomIn() {
    HapticFeedback.selectionClick();
    _followPlayhead = true;
    _setZoom(_zoom * 1.55, anchorProgress: widget.progress);
  }

  void _zoomOut() {
    HapticFeedback.selectionClick();
    _setZoom(_zoom / 1.55, anchorProgress: widget.progress);
  }

  void _zoomFit() {
    HapticFeedback.selectionClick();
    _followPlayhead = true;
    _viewStart = 0.0;
    _setZoom(1.0, anchorProgress: 0.5);
  }

  void _panByPixels(double dx, double width) {
    if (width <= 0 || _zoom <= 1.01) return;
    final delta = -(dx / width) * _viewWidth;
    setState(() {
      _followPlayhead = false;
      _viewStart += delta;
      _clampView();
    });
  }

  void _seekFromLocalX(double localX, double width) {
    if (width <= 0) return;
    final t = (_viewStart + (localX / width) * _viewWidth).clamp(0.0, 1.0);
    widget.onSeek(t);
  }

  void _ensurePlayheadVisible() {
    if (!_followPlayhead || _panning || _zoom <= 1.01) return;
    final p = widget.progress;
    final margin = _viewWidth * 0.12;
    if (p < _viewStart + margin) {
      _viewStart = (p - margin).clamp(0.0, 1.0 - _viewWidth);
    } else if (p > _viewStart + _viewWidth - margin) {
      _viewStart = (p - _viewWidth + margin).clamp(0.0, 1.0 - _viewWidth);
    }
  }

  @override
  void didUpdateWidget(covariant WaveformPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_externalZoom && oldWidget.zoom != widget.zoom) {
      _clampView();
      if (widget.zoom <= 1.05) {
        _viewStart = 0.0;
        _followPlayhead = true;
      } else {
        _ensurePlayheadVisible();
      }
    }
    if (widget.isPlaying && widget.progress != oldWidget.progress) {
      _ensurePlayheadVisible();
    }
  }

  @override
  Widget build(BuildContext context) {
    final energy = widget.isPlaying
        ? sampleAudioEnvelope(
                widget.envelope,
                widget.position,
                widget.duration,
              ) *
              widget.volume
        : 0.0;

    if (widget.isPlaying) _ensurePlayheadVisible();

    final viewEnd = (_viewStart + _viewWidth).clamp(0.0, 1.0);
    final showHeader = widget.showZoomControls || widget.showTimeAndMeter;
    final zoomLabel = _zoom <= 1.05
        ? '١×'
        : '${_zoom.toStringAsFixed(_zoom >= 10 ? 0 : 1)}×';

    return GlassPanel(
      borderRadius: 16,
      blurSigma: 20,
      tint: AppTheme.palette.isDark ? AppTheme.waveform : null,
      borderColor: widget.isPlaying
          ? AppTheme.waveform.withValues(alpha: 0.35 + energy * 0.4)
          : AppTheme.glassBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeader)
            Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                widget.compact ? 5 : 10,
                10,
                widget.compact ? 2 : 4,
              ),
              child: Row(
                children: [
                  if (widget.showZoomControls)
                    WaveformZoomControls(
                      zoomLabel: zoomLabel,
                      canZoomOut: _zoom > _minZoom + 0.01,
                      canZoomIn: _zoom < _maxZoom - 0.01,
                      onZoomIn: _zoomIn,
                      onZoomOut: _zoomOut,
                      onFit: _zoomFit,
                      compact: widget.compact,
                    ),
                  if (widget.showZoomControls && widget.showTimeAndMeter)
                    const SizedBox(width: 6),
                  if (widget.showTimeAndMeter)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.glassFill,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.glassBorder),
                      ),
                      child: Text(
                        '${_fmt(widget.position)} / ${_fmt(widget.duration)}',
                        style: TextStyle(
                          color: AppTheme.waveform,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  const Spacer(),
                ],
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, showHeader ? 0 : (widget.compact ? 4 : 6), 12, 0),
            child: SizedBox(
              height: widget.compact ? 12 : 16,
              child: CustomPaint(
                painter: _TimelinePainter(
                  duration: widget.duration,
                  viewStart: _viewStart,
                  viewEnd: viewEnd,
                ),
                size: Size.infinite,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, 0, 8, widget.compact ? 5 : 8),
              child: Row(
                children: [
                  if (widget.showTimeAndMeter) ...[
                    ProVuMeter(
                      envelope: widget.envelope,
                      duration: widget.duration,
                      isPlaying: widget.isPlaying,
                      getPosition: widget.getLivePosition,
                      volume: widget.volume,
                      width: widget.compact ? 18 : 24,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final h = constraints.maxHeight;
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: (_) {
                            _panning = true;
                            _zoomAtScaleStart = _zoom;
                          },
                          onScaleUpdate: (d) {
                            if (d.pointerCount >= 2) {
                              final focalT =
                                  (_viewStart +
                                          (d.localFocalPoint.dx / w) *
                                              _viewWidth)
                                      .clamp(0.0, 1.0);
                              _setZoom(
                                _zoomAtScaleStart * d.scale,
                                anchorProgress: focalT,
                              );
                            } else if (_zoom > 1.01) {
                              _panByPixels(d.focalPointDelta.dx, w);
                            } else {
                              _seekFromLocalX(d.localFocalPoint.dx, w);
                            }
                          },
                          onScaleEnd: (_) {
                            _panning = false;
                          },
                          onTapUp: (d) {
                            _followPlayhead = true;
                            _seekFromLocalX(d.localPosition.dx, w);
                          },
                          onDoubleTap: _zoomIn,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Stack(
                              children: [
                                CustomPaint(
                                  size: Size(w, h),
                                  painter: _WaveformPainter(
                                    peaks: widget.peaks.isEmpty
                                        ? const <double>[]
                                        : widget.peaks,
                                    progress: widget.progress,
                                    energy: widget.isPlaying
                                        ? energy.clamp(0.0, 1.0)
                                        : 0,
                                    viewStart: _viewStart,
                                    viewWidth: _viewWidth,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Mini overview scrubber when zoomed
          if (_zoom > 1.05)
            Padding(
              padding: const EdgeInsets.fromLTRB(40, 0, 12, 8),
              child: _OverviewBar(
                peaks: widget.peaks,
                progress: widget.progress,
                viewStart: _viewStart,
                viewWidth: _viewWidth,
                onSeek: (t) {
                  setState(() {
                    _followPlayhead = true;
                    _viewStart = (t - _viewWidth * 0.5).clamp(
                      0.0,
                      math.max(0.0, 1.0 - _viewWidth),
                    );
                  });
                  widget.onSeek(t.clamp(0.0, 1.0));
                },
                onPanView: (start) {
                  setState(() {
                    _followPlayhead = false;
                    _viewStart = start.clamp(
                      0.0,
                      math.max(0.0, 1.0 - _viewWidth),
                    );
                  });
                },
              ),
            ),
        ],
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class WaveformZoomControls extends StatelessWidget {
  const WaveformZoomControls({
    super.key,
    required this.zoomLabel,
    required this.canZoomIn,
    required this.canZoomOut,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
    this.compact = false,
  });

  final String zoomLabel;
  final bool canZoomIn;
  final bool canZoomOut;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFit;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.bg.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(
            Icons.remove_rounded,
            onZoomOut,
            enabled: canZoomOut,
            tip: 'کورتکردنەوە',
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 3 : 4),
            child: Text(
              zoomLabel,
              style: TextStyle(
                color: AppTheme.waveform,
                fontSize: compact ? 10.5 : 11,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _btn(
            Icons.add_rounded,
            onZoomIn,
            enabled: canZoomIn,
            tip: 'درێژکردنەوە',
          ),
          _btn(Icons.fit_screen_rounded, onFit, tip: '١× تەواو'),
        ],
      ),
    );
  }

  Widget _btn(
    IconData icon,
    VoidCallback onTap, {
    bool enabled = true,
    String? tip,
  }) {
    final child = InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: EdgeInsets.all(compact ? 4 : 5),
        child: Icon(
          icon,
          size: compact ? 14 : 16,
          color: enabled ? AppTheme.textPrimary : AppTheme.textMuted,
        ),
      ),
    );
    if (tip == null) return child;
    return Tooltip(message: tip, child: child);
  }
}

class _OverviewBar extends StatelessWidget {
  const _OverviewBar({
    required this.peaks,
    required this.progress,
    required this.viewStart,
    required this.viewWidth,
    required this.onSeek,
    required this.onPanView,
  });

  final List<double> peaks;
  final double progress;
  final double viewStart;
  final double viewWidth;
  final ValueChanged<double> onSeek;
  final ValueChanged<double> onPanView;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: LayoutBuilder(
        builder: (context, c) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => onSeek(d.localPosition.dx / c.maxWidth),
            onHorizontalDragUpdate: (d) {
              final t = (d.localPosition.dx / c.maxWidth).clamp(0.0, 1.0);
              onPanView(t - viewWidth * 0.5);
            },
            child: CustomPaint(
              size: Size(c.maxWidth, c.maxHeight),
              painter: _OverviewPainter(
                peaks: peaks,
                progress: progress,
                viewStart: viewStart,
                viewWidth: viewWidth,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OverviewPainter extends CustomPainter {
  _OverviewPainter({
    required this.peaks,
    required this.progress,
    required this.viewStart,
    required this.viewWidth,
  }) : isDark = AppTheme.palette.isDark;

  final List<double> peaks;
  final double progress;
  final double viewStart;
  final double viewWidth;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(6),
    );
    canvas.drawRRect(r, Paint()..color = AppTheme.well);

    final mid = size.height / 2;
    canvas.drawLine(
      Offset(0, mid),
      Offset(size.width, mid),
      Paint()
        ..color = AppTheme.border.withValues(alpha: 0.45)
        ..strokeWidth = 1,
    );
    if (peaks.isNotEmpty) {
      final cols = math.max(1, size.width.round());
      final paint = Paint()
        ..color = AppTheme.waveformDim
        ..strokeWidth = 1
        ..strokeCap = StrokeCap.round;
      for (var col = 0; col < cols; col++) {
        final from = ((col * peaks.length) / cols).floor();
        final to = (((col + 1) * peaks.length) / cols)
            .ceil()
            .clamp(from + 1, peaks.length);
        var maxH = 0.0;
        for (var j = from; j < to; j++) {
          if (peaks[j] > maxH) maxH = peaks[j];
        }
        if (maxH < 0.012) continue;
        final x = col + 0.5;
        final h = maxH * size.height * 0.42;
        canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), paint);
      }
    }

    final left = size.width * viewStart;
    final width = size.width * viewWidth;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 1, width, size.height - 2),
        const Radius.circular(4),
      ),
      Paint()
        ..color = AppTheme.waveform.withValues(alpha: 0.18)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 1, width, size.height - 2),
        const Radius.circular(4),
      ),
      Paint()
        ..color = AppTheme.waveform.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final px = size.width * progress.clamp(0.0, 1.0);
    canvas.drawLine(
      Offset(px, 0),
      Offset(px, size.height),
      Paint()
        ..color = AppTheme.playhead.withValues(alpha: 0.7)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _OverviewPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.viewStart != viewStart ||
      oldDelegate.viewWidth != viewWidth ||
      oldDelegate.peaks != peaks ||
      oldDelegate.isDark != isDark;
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter({
    required this.duration,
    required this.viewStart,
    required this.viewEnd,
  });

  final Duration duration;
  final double viewStart;
  final double viewEnd;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.border
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      paint,
    );

    final totalSec = math.max(duration.inMilliseconds / 1000.0, 1.0);
    final startSec = viewStart * totalSec;
    final endSec = viewEnd * totalSec;
    final span = math.max(endSec - startSec, 0.01);

    double step;
    if (span <= 8) {
      step = 1;
    } else if (span <= 30) {
      step = 5;
    } else if (span <= 90) {
      step = 10;
    } else if (span <= 240) {
      step = 30;
    } else {
      step = 60;
    }

    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    final first = (startSec / step).floor() * step;
    for (var t = first; t <= endSec + 0.001; t += step) {
      if (t < startSec - 0.01) continue;
      final x = ((t - startSec) / span) * size.width;
      canvas.drawLine(
        Offset(x, size.height - 5),
        Offset(x, size.height),
        paint,
      );
      final m = (t ~/ 60).toString();
      final s = (t % 60).floor().toString().padLeft(2, '0');
      textPainter.text = TextSpan(
        text: '$m:$s',
        style: TextStyle(color: AppTheme.textMuted, fontSize: 9),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(x - textPainter.width / 2, 0));
    }
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter oldDelegate) =>
      oldDelegate.duration != duration ||
      oldDelegate.viewStart != viewStart ||
      oldDelegate.viewEnd != viewEnd;
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.peaks,
    required this.progress,
    required this.energy,
    required this.viewStart,
    required this.viewWidth,
  }) : isDark = AppTheme.palette.isDark;

  final List<double> peaks;
  final double progress;
  final double energy;
  final double viewStart;
  final double viewWidth;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = AppTheme.well;
    canvas.drawRect(Offset.zero & size, bg);

    final grid = Paint()
      ..color = AppTheme.border.withValues(alpha: AppTheme.palette.isDark ? 0.35 : 0.55)
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    if (peaks.isEmpty) return;

    final mid = size.height / 2;
    canvas.drawLine(
      Offset(0, mid),
      Offset(size.width, mid),
      Paint()
        ..color = AppTheme.border.withValues(alpha: isDark ? 0.4 : 0.55)
        ..strokeWidth = 1,
    );

    final viewEnd = (viewStart + viewWidth).clamp(0.0, 1.0);
    final last = math.max(0, peaks.length - 1);
    final i0 = (viewStart * last).floor().clamp(0, last);
    final i1 = (viewEnd * last).ceil().clamp(0, last);
    final peakSpan = math.max(1, i1 - i0 + 1);
    final columns = math.max(1, size.width.round()).clamp(1, 4096);

    final rel = viewWidth <= 1e-9
        ? 0.0
        : ((progress - viewStart) / viewWidth).clamp(-0.05, 1.05);
    final playedX = size.width * rel;

    if (rel > 0) {
      canvas.drawRect(
        Rect.fromLTRB(0, 0, playedX.clamp(0.0, size.width), size.height),
        Paint()..color = AppTheme.waveform.withValues(alpha: 0.045),
      );
    }

    final amp = size.height * 0.48;
    final stroke = isDark ? 1.15 : 1.45;
    final playedPaint = Paint()
      ..color = AppTheme.waveform
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final dimPaint = Paint()
      ..color = AppTheme.waveformDim
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final glowPaint = Paint()
      ..color = AppTheme.waveformGlow.withValues(alpha: 0.22 + energy * 0.12)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 2.2);

    final zoomedOut = peakSpan > columns * 1.25;
    for (var col = 0; col < columns; col++) {
      double maxH;
      if (zoomedOut) {
        final from = i0 + ((col * peakSpan) / columns).floor();
        final to = (i0 + (((col + 1) * peakSpan) / columns).ceil())
            .clamp(from + 1, i1 + 1);
        maxH = 0.0;
        for (var j = from; j < to; j++) {
          if (peaks[j] > maxH) maxH = peaks[j];
        }
      } else {
        final t = columns <= 1 ? 0.0 : col / (columns - 1);
        final idx = i0 + t * (i1 - i0);
        final lo = idx.floor().clamp(0, last);
        final hi = math.min(last, lo + 1);
        final frac = idx - lo;
        maxH = peaks[lo] * (1 - frac) + peaks[hi] * frac;
      }
      if (maxH < 0.004) continue;

      final x = col + 0.5;
      final h = maxH * amp;
      final played = x <= playedX;
      if (played && maxH > 0.22) {
        canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), glowPaint);
      }
      canvas.drawLine(
        Offset(x, mid - h),
        Offset(x, mid + h),
        played ? playedPaint : dimPaint,
      );
    }

    if (rel >= -0.02 && rel <= 1.02) {
      canvas.drawLine(
        Offset(playedX, 0),
        Offset(playedX, size.height),
        Paint()
          ..color = AppTheme.playhead
          ..strokeWidth = 1.35,
      );
      final tip = Paint()..color = AppTheme.playhead;
      canvas.drawPath(
        Path()
          ..moveTo(playedX, 0)
          ..lineTo(playedX + 5, 7)
          ..lineTo(playedX - 5, 7)
          ..close(),
        tip,
      );
      canvas.drawPath(
        Path()
          ..moveTo(playedX, size.height)
          ..lineTo(playedX + 5, size.height - 7)
          ..lineTo(playedX - 5, size.height - 7)
          ..close(),
        tip,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.peaks != peaks ||
      oldDelegate.energy != energy ||
      oldDelegate.viewStart != viewStart ||
      oldDelegate.viewWidth != viewWidth ||
      oldDelegate.isDark != isDark;
}
