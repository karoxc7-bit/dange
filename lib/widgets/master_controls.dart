import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/locale_controller.dart';
import '../models/effect_settings.dart';
import '../theme/app_theme.dart';
import 'glass_panel.dart';
import 'knobs.dart';
import 'pro_vu_meter.dart';

class MasterControlsBar extends StatelessWidget {
  const MasterControlsBar({
    super.key,
    required this.master,
    required this.onChanged,
    required this.onExport,
    required this.isBusy,
    required this.envelope,
    required this.duration,
    required this.isPlaying,
    required this.getLivePosition,
    this.compact = false,
    this.dense = false,
  });

  final MasterSettings master;
  final void Function({double? volume, double? pan, double? compression})
  onChanged;
  final VoidCallback onExport;
  final bool isBusy;
  final List<double> envelope;
  final Duration duration;
  final bool isPlaying;
  final Duration Function() getLivePosition;
  final bool compact;

  /// Mobile landscape: the shortest possible strip so the racks keep height.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    // A narrow bar cannot fit full-size knobs plus the export button, so it
    // falls back to the dense sizing used in mobile landscape.
    return LayoutBuilder(
      builder: (context, box) => _bar(context, dense || box.maxWidth < 430),
    );
  }

  Widget _bar(BuildContext context, bool dense) {
    final t = context.watch<LocaleController>().strings;
    return GlassPanel(
      borderRadius: 16,
      blurSigma: 20,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: dense ? 6 : (compact ? 8 : 12),
      ),
      child: Row(
        children: [
          // The meter and knobs scale down together rather than pushing the
          // export button off the edge of a narrow strip.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The slim strip leaves metering to the waveform panel.
                  if (!dense) ...[
                    SizedBox(
                      width: compact ? 56 : 72,
                      height: compact ? 40 : 48,
                      child: ProVuMeter(
                        envelope: envelope,
                        duration: duration,
                        isPlaying: isPlaying,
                        getPosition: getLivePosition,
                        volume: master.volume,
                        width: compact ? 40 : 48,
                        vertical: false,
                      ),
                    ),
                    SizedBox(width: compact ? 10 : 16),
                  ],
                  RotaryKnob(
                    label: t.masterVolume,
                    value: (master.volume / 1.5).clamp(0.0, 1.0),
                    size: dense ? 32 : (compact ? 48 : 58),
                    color: AppTheme.noise,
                    captionSide: dense
                        ? KnobCaption.trailing
                        : KnobCaption.below,
                    onChanged: (v) => onChanged(volume: v * 1.5),
                  ),
                  SizedBox(width: dense ? 14 : (compact ? 10 : 18)),
                  RotaryKnob(
                    label: 'Pan',
                    value: (master.pan + 1) / 2,
                    size: dense ? 30 : (compact ? 42 : 48),
                    color: const Color(0xFF94A3B8),
                    captionSide: dense
                        ? KnobCaption.trailing
                        : KnobCaption.below,
                    onChanged: (v) => onChanged(pan: v * 2 - 1),
                  ),
                  SizedBox(width: dense ? 14 : (compact ? 10 : 18)),
                  RotaryKnob(
                    label: 'Compression',
                    value: master.compression,
                    size: dense ? 30 : (compact ? 42 : 48),
                    color: AppTheme.warning,
                    captionSide: dense
                        ? KnobCaption.trailing
                        : KnobCaption.below,
                    onChanged: (v) => onChanged(compression: v),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: dense ? 8 : 12),
          _ExportButton(
            isBusy: isBusy,
            onExport: onExport,
            compact: compact,
            dense: dense,
          ),
        ],
      ),
    );
  }
}

class _ExportButton extends StatefulWidget {
  const _ExportButton({
    required this.isBusy,
    required this.onExport,
    required this.compact,
    this.dense = false,
  });

  final bool isBusy;
  final VoidCallback onExport;
  final bool compact;
  final bool dense;

  @override
  State<_ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends State<_ExportButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleController>().strings;
    final fmt = context.watch<LocaleController>().exportFormat.label;
    final label = widget.isBusy ? t.processing : t.exportLabel(fmt);
    final button = GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.isBusy ? null : widget.onExport,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: AppTheme.animFast,
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          padding: EdgeInsets.symmetric(
            horizontal: widget.dense ? 11 : (widget.compact ? 14 : 20),
            vertical: widget.dense ? 8 : (widget.compact ? 12 : 14),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              colors: widget.isBusy
                  ? [AppTheme.border, AppTheme.surfaceRaised]
                  : const [Color(0xFF34D399), Color(0xFF10B981)],
            ),
            boxShadow: widget.isBusy
                ? null
                : AppTheme.softGlow(AppTheme.success, alpha: 0.4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isBusy)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white70,
                  ),
                )
              else
                Icon(
                  Icons.save_alt_rounded,
                  color: Colors.black,
                  size: widget.dense ? 16 : 18,
                ),
              // Landscape phones only have room for the icon; the label lives
              // in the tooltip there.
              if (!widget.dense) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                    softWrap: false,
                    overflow: TextOverflow.fade,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return widget.dense ? Tooltip(message: label, child: button) : button;
  }
}

class TransportControls extends StatelessWidget {
  const TransportControls({
    super.key,
    required this.isPlaying,
    required this.enabled,
    required this.onPlay,
    required this.onPause,
    required this.onStop,
    required this.onImport,
    required this.loopEnabled,
    required this.onLoopChanged,
    required this.fxBypassed,
    required this.onFxBypassChanged,
    this.compact = false,
    this.dense = false,
  });

  final bool isPlaying;
  final bool enabled;
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final VoidCallback onStop;
  final VoidCallback onImport;
  final bool loopEnabled;
  final ValueChanged<bool> onLoopChanged;
  final bool fxBypassed;
  final ValueChanged<bool> onFxBypassChanged;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleController>().strings;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 2 : 4, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.bg.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact)
            _TransportBtn(
              icon: Icons.folder_open_rounded,
              onPressed: onImport,
              tooltip: t.importTooltip,
              color: AppTheme.textSecondary,
            ),
          _TransportBtn(
            icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            onPressed: enabled ? (isPlaying ? onPause : onPlay) : null,
            tooltip: isPlaying ? t.pause : t.play,
            filled: true,
            color: AppTheme.success,
            dense: dense,
          ),
          _TransportBtn(
            icon: Icons.stop_rounded,
            onPressed: enabled ? onStop : null,
            tooltip: t.stop,
            color: AppTheme.danger,
            dense: dense,
          ),
          _TransportBtn(
            icon: Icons.repeat_rounded,
            onPressed: enabled ? () => onLoopChanged(!loopEnabled) : null,
            tooltip: loopEnabled ? t.loopOn : t.loopOff,
            color: AppTheme.accent,
            active: loopEnabled,
            dense: dense,
          ),
          _HoldTransportBtn(
            icon: Icons.filter_alt_off_rounded,
            enabled: enabled,
            active: fxBypassed,
            tooltip: t.fxBypassHold,
            color: AppTheme.warning,
            onHoldChanged: onFxBypassChanged,
            dense: dense,
          ),
        ],
      ),
    );
  }
}

class _TransportBtn extends StatefulWidget {
  const _TransportBtn({
    required this.icon,
    required this.onPressed,
    required this.color,
    this.tooltip,
    this.filled = false,
    this.active = false,
    this.dense = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final String? tooltip;
  final bool filled;
  final bool active;
  final bool dense;

  @override
  State<_TransportBtn> createState() => _TransportBtnState();
}

class _TransportBtnState extends State<_TransportBtn> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final lit = widget.filled || widget.active;
    final child = MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _hover && enabled ? 1.08 : 1.0,
          duration: AppTheme.animFast,
          child: AnimatedContainer(
            duration: AppTheme.animFast,
            margin: EdgeInsets.symmetric(
              horizontal: widget.dense ? 2 : 3,
              vertical: widget.dense ? 2 : 3,
            ),
            width: widget.dense ? 34 : 40,
            height: widget.dense ? 34 : 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: lit
                  ? (enabled
                        ? widget.color
                        : widget.color.withValues(alpha: 0.25))
                  : (_hover && enabled
                        ? widget.color.withValues(alpha: 0.15)
                        : Colors.transparent),
              boxShadow: lit && enabled
                  ? AppTheme.softGlow(widget.color, alpha: 0.45)
                  : null,
              border: lit
                  ? null
                  : Border.all(
                      color: enabled
                          ? widget.color.withValues(alpha: 0.5)
                          : AppTheme.border,
                    ),
            ),
            child: Icon(
              widget.icon,
              size: widget.dense ? 19 : 22,
              color: lit
                  ? Colors.black
                  : (enabled ? widget.color : AppTheme.textMuted),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip == null) return child;
    return Tooltip(message: widget.tooltip!, child: child);
  }
}

/// Press-and-hold button: fires [onHoldChanged](true) on press, false on release.
class _HoldTransportBtn extends StatefulWidget {
  const _HoldTransportBtn({
    required this.icon,
    required this.enabled,
    required this.active,
    required this.color,
    required this.onHoldChanged,
    this.tooltip,
    this.dense = false,
  });

  final IconData icon;
  final bool enabled;
  final bool active;
  final Color color;
  final ValueChanged<bool> onHoldChanged;
  final String? tooltip;
  final bool dense;

  @override
  State<_HoldTransportBtn> createState() => _HoldTransportBtnState();
}

class _HoldTransportBtnState extends State<_HoldTransportBtn> {
  bool _hover = false;

  void _set(bool on) {
    if (!widget.enabled) return;
    widget.onHoldChanged(on);
  }

  @override
  Widget build(BuildContext context) {
    final lit = widget.active;
    final child = MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) {
        setState(() => _hover = false);
        if (widget.active) _set(false);
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: (_hover || lit) && widget.enabled ? 1.08 : 1.0,
          duration: AppTheme.animFast,
          child: AnimatedContainer(
            duration: AppTheme.animFast,
            margin: EdgeInsets.symmetric(
              horizontal: widget.dense ? 2 : 3,
              vertical: widget.dense ? 2 : 3,
            ),
            width: widget.dense ? 34 : 40,
            height: widget.dense ? 34 : 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: lit
                  ? widget.color
                  : (_hover && widget.enabled
                        ? widget.color.withValues(alpha: 0.15)
                        : Colors.transparent),
              boxShadow: lit
                  ? AppTheme.softGlow(widget.color, alpha: 0.5)
                  : null,
              border: lit
                  ? null
                  : Border.all(
                      color: widget.enabled
                          ? widget.color.withValues(alpha: 0.5)
                          : AppTheme.border,
                    ),
            ),
            child: Icon(
              widget.icon,
              size: widget.dense ? 17 : 20,
              color: lit
                  ? Colors.black
                  : (widget.enabled ? widget.color : AppTheme.textMuted),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip == null) return child;
    return Tooltip(message: widget.tooltip!, child: child);
  }
}
