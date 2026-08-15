import 'package:flutter/material.dart';

import '../models/effect_settings.dart';
import 'effect_chrome.dart';
import 'knobs.dart';

class EffectModuleCard extends StatelessWidget {
  const EffectModuleCard({
    super.key,
    required this.index,
    required this.title,
    required this.color,
    required this.settings,
    required this.knobLabels,
    required this.onToggle,
    required this.onGainChanged,
    required this.onKnobChanged,
    this.knobFormats = const {},
    this.minDb = -48,
    this.maxDb = 12,
    this.dense = false,
    this.icon,
    this.faderWidth,
  });

  final int index;
  final String title;
  final Color color;
  final EffectModuleSettings settings;
  final Map<String, String> knobLabels;

  /// Optional per-knob value formatter (e.g. seconds for decay).
  final Map<String, String Function(double)> knobFormats;
  final ValueChanged<bool> onToggle;
  final ValueChanged<double> onGainChanged;
  final void Function(String key, double value) onKnobChanged;
  final double minDb;
  final double maxDb;
  final bool dense;
  final IconData? icon;
  final double? faderWidth;

  IconData get _icon {
    if (icon != null) return icon!;
    return switch (index) {
      3 => Icons.repeat_rounded,
      4 => Icons.graphic_eq_rounded,
      5 => Icons.trending_up_rounded,
      _ => Icons.tune_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final enabled = settings.enabled;
    final entries = knobLabels.entries.toList();
    final knobSize = dense
        ? (entries.length <= 2 ? 38.0 : 34.0)
        : (entries.length <= 1 ? 58.0 : 46.0);
    final captionSide =
        dense ? KnobCaption.trailing : KnobCaption.below;

    return EffectCardShell(
      color: color,
      enabled: enabled,
      padding: EdgeInsets.fromLTRB(
        dense ? 8 : 10,
        dense ? 8 : 12,
        dense ? 8 : 10,
        dense ? 6 : 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EffectPowerHeader(
            title: title,
            color: color,
            enabled: enabled,
            onToggle: onToggle,
            icon: _icon,
            dense: dense,
            subtitle: dense ? null : '#$index',
          ),
          SizedBox(height: dense ? 6 : 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: faderWidth ?? (dense ? 58.0 : 72.0),
                  child: VerticalDbFader(
                    valueDb: settings.gainDb.clamp(minDb, maxDb),
                    onChanged: onGainChanged,
                    color: color,
                    minDb: minDb,
                    maxDb: maxDb,
                    dense: dense,
                  ),
                ),
                SizedBox(width: dense ? 2 : 4),
                Expanded(
                  child: Center(
                    child: dense
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < entries.length; i++) ...[
                                if (i > 0) const SizedBox(height: 6),
                                RotaryKnob(
                                  label: entries[i].value,
                                  value:
                                      settings.knobs[entries[i].key] ?? 0.5,
                                  color: color,
                                  size: knobSize,
                                  dense: true,
                                  captionSide: captionSide,
                                  format: knobFormats[entries[i].key],
                                  onChanged: (v) =>
                                      onKnobChanged(entries[i].key, v),
                                ),
                              ],
                            ],
                          )
                        : Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 12,
                            children: entries.map((e) {
                              return RotaryKnob(
                                label: e.value,
                                value: settings.knobs[e.key] ?? 0.5,
                                color: color,
                                size: knobSize,
                                format: knobFormats[e.key],
                                onChanged: (v) => onKnobChanged(e.key, v),
                              );
                            }).toList(),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
