import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../controllers/locale_controller.dart';
import '../models/effect_settings.dart';
import '../theme/app_theme.dart';
import 'effect_chrome.dart';

/// One noise-cancellation control: what it is called, what it does, and where
/// its value lives in [EffectModuleSettings.knobs].
class NoiseParam {
  const NoiseParam({
    required this.key,
    required this.title,
    required this.icon,
    required this.summary,
    required this.help,
    this.aiManaged = false,
  });

  final String key;
  final String title;
  final IconData icon;

  /// One-line description shown under the title.
  final String summary;

  /// Full explanation shown in the tooltip / expandable help.
  final String help;

  /// True when AI Smart Mode takes this parameter over.
  final bool aiManaged;
}

const kNoiseParams = <NoiseParam>[
  NoiseParam(
    key: 'reduction',
    title: 'Noise Reduction — بڕی لابردن',
    icon: Icons.noise_control_off_rounded,
    summary: 'چەندە دەنگی پاشبنەما لاببرێت',
    help:
        'دیاری دەکات چەندە دەنگی پاشبنەما لاببرێت.\n'
        'نرخی کەم: دەنگی سروشتی زیاتر دەپارێزێت.\n'
        'نرخی بەرز: نۆیسی زیاتر لادەبات، بەڵام ئەگەر زۆر بەرز بێت '
        'ڕەنگە دەنگی مرۆڤ دەستکاری بکات.\n'
        'پێشنیار: ٦٠٪–٨٠٪ بۆ زۆربەی تۆمارەکان.',
  ),
  NoiseParam(
    key: 'threshold',
    title: 'Threshold — ئاستی ناسینەوە',
    icon: Icons.horizontal_rule_rounded,
    aiManaged: true,
    summary: 'کام دەنگ وەک نۆیس بناسرێت',
    help:
        'دیاری دەکات کام دەنگ وەک نۆیس بناسرێت.\n'
        'نرخی کەم: تەنها دەنگی زۆر نزم وەک نۆیس دەژمێردرێت — '
        'پاراستنی زیاتر بۆ دەنگی مرۆڤ.\n'
        'نرخی بەرز: دەنگی بەرزتریش لادەبرێت — پاککردنەوەی توندتر.\n'
        'ئەم پارامیتەرە پێشگیری لە لابردنی بەشە گرنگەکانی دەنگی مرۆڤ دەکات.',
  ),
  NoiseParam(
    key: 'sensitivity',
    title: 'Sensitivity — هەستیاری',
    icon: Icons.psychology_rounded,
    aiManaged: true,
    summary: 'زیرەکی جیاکردنەوەی دەنگ لە نۆیس',
    help:
        'دیاری دەکات سیستەم چەند زیرەک بێت لە جیاکردنەوەی '
        'دەنگی مرۆڤ لە نۆیس.\n'
        'هەستیاری بەرز: نۆیسی زیاتر دەناسێت و خێراتر کار دەکات.\n'
        'هەستیاری نزم: تەنها نۆیسی ڕوون دەناسێت و دەنگ دەستکاری ناکات.',
  ),
  NoiseParam(
    key: 'voiceProtect',
    title: 'Voice Protection — پاراستنی دەنگ',
    icon: Icons.record_voice_over_rounded,
    aiManaged: true,
    summary: 'دەنگی مرۆڤ سروشتی و بێ زیان دەمێنێت',
    help:
        'ئەو فیچرەیە کە دەنگی مرۆڤ لە کاتی پاککردنەوەدا دەپارێزێت.\n'
        'باندی قسەکردن (١٨٠Hz–٦kHz) کەمتر دەستکاری دەکرێت، '
        'بۆ ئەوەی دەنگەکە ڕوون، سروشتی و بێ زیان بمێنێتەوە.\n'
        'ئەگەر هەست بکەیت دەنگ باریک یان «ژێر ئاو» بووە، ئەمە بەرزتر بکە.',
  ),
  NoiseParam(
    key: 'wind',
    title: 'Wind Noise — دەنگی با',
    icon: Icons.air_rounded,
    aiManaged: true,
    summary: 'با، هەناسە و پەپوولەی مایک',
    help:
        'دەنگی با، هەناسەی توند یان پەپوولەکانی مایک (P/B) کەم دەکات، '
        'بەبێ کاریگەری بەرچاو لەسەر دەنگی مرۆڤ.\n'
        'ئەم دەنگانە لە خوار بنیاتی دەنگی مرۆڤدان، بۆیە بە ئارامی لادەبرێن.',
  ),
  NoiseParam(
    key: 'hiss',
    title: 'Hiss & Hum — هیس و کارەبا',
    icon: Icons.electrical_services_rounded,
    aiManaged: true,
    summary: 'هیسی مایک و زرمەی کارەبا ٥٠/٦٠Hz',
    help:
        'دەنگی هیس (شششش) و زرمەی کارەبا (Hum لە ٥٠Hz و ٦٠Hz و '
        'هارمۆنیکەکانیان) لادەبات.\n'
        'فلتەرەکان زۆر باریکن، بۆیە تەنها ئەو فریکوێنسیانە دەگرن و '
        'دەنگی مرۆڤ دەستکاری ناکەن.',
  ),
  NoiseParam(
    key: 'artifact',
    title: 'Artifact Reduction — دەنگی دەستکرد',
    icon: Icons.auto_fix_high_rounded,
    aiManaged: true,
    summary: 'لابردنی زرمە و لەرەی دەستکرد',
    help:
        'دوای پاککردنەوە هەندێک جار دەنگی دەستکرد (musical noise) '
        'دروست دەبێت — وەک لەرە یان زرمەی مۆسیقایی.\n'
        'ئەم پارامیتەرە ئەو دەنگانە کەم دەکات و دەنگەکە سروشتیتر دەکات.\n'
        'نرخی بەرز: نەرمتر و پاکتر، بەڵام کەمێک کەمتر توند.',
  ),
];

/// The three controls that matter for everyday cleanup. Basic mode shows only
/// these so the card stays readable on a phone; advanced mode shows all eight.
const kNoiseBasicKeys = {'reduction', 'voiceProtect', 'hiss'};

/// Shared value resolution: AI Smart Mode overrides most sliders, so the UI
/// shows what the engine actually chose rather than a stale manual number.
class _NoiseValues {
  const _NoiseValues(this.settings, this.analysis);

  final EffectModuleSettings settings;
  final Map<String, double>? analysis;

  double raw(String key) => settings.knobs[key] ?? kNoiseDefaults[key] ?? 0.5;

  bool get aiOn => raw('aiSmart') > 0.5;

  double effective(String key) {
    if (aiOn) {
      final a = analysis?[key];
      if (a != null) return a.clamp(0.0, 1.0);
    }
    return raw(key).clamp(0.0, 1.0);
  }

  bool isAutomated(NoiseParam p) => aiOn && p.aiManaged;

  /// Human-readable summary of what the engine is dealing with.
  String profileLabel({required bool bypassed}) {
    if (bypassed) return 'بەراورد: دەنگی ئەسڵی';
    final a = analysis;
    if (a == null) {
      final r = effective('reduction');
      if (r < 0.3) return 'پاککردنەوەی سووک';
      if (r < 0.65) return 'پاککردنەوەی هاوسەنگ';
      return 'پاککردنەوەی توند';
    }
    final snr = a['snr'] ?? 0;
    if (snr > 34) return 'تۆمارێکی پاک · SNR ${snr.round()}dB';
    if (snr > 20) return 'نۆیسی کەم · SNR ${snr.round()}dB';
    if (snr > 12) return 'نۆیسی مامناوەند · SNR ${snr.round()}dB';
    return 'نۆیسی زۆر · SNR ${snr.round()}dB';
  }
}

/// Studio-grade noise cancellation module, in the spirit of Waves Clarity VX
/// and iZotope RX: spectral display, labelled sliders with numeric readouts,
/// inline help, AI Smart Mode and an A/B compare button.
class NoisePanel extends StatelessWidget {
  const NoisePanel({
    super.key,
    required this.settings,
    required this.onToggle,
    required this.onKnobChanged,
    required this.onGainChanged,
    required this.isPlaying,
    required this.canPreview,
    required this.onPreviewToggle,
    required this.bypassed,
    required this.onBypassChanged,
    required this.advanced,
    required this.onAdvancedChanged,
    required this.onOpenFullView,
    this.analysis,
  });

  final EffectModuleSettings settings;
  final ValueChanged<bool> onToggle;
  final void Function(String key, double value) onKnobChanged;
  final ValueChanged<double> onGainChanged;
  final bool isPlaying;
  final bool canPreview;
  final VoidCallback onPreviewToggle;

  /// True while the user is listening to the untouched original (A/B).
  final bool bypassed;
  final ValueChanged<bool> onBypassChanged;

  /// Basic = three controls, advanced = all eight.
  final bool advanced;
  final ValueChanged<bool> onAdvancedChanged;

  /// Opens the full-size editor where every parameter is visible at once.
  final VoidCallback onOpenFullView;

  /// What AI Smart Mode measured, when available.
  final Map<String, double>? analysis;

  static Color get _color => AppTheme.noise;

  @override
  Widget build(BuildContext context) {
    final enabled = settings.enabled;
    final v = _NoiseValues(settings, analysis);
    final color = _color;
    final params = advanced
        ? kNoiseParams
        : kNoiseParams.where((p) => kNoiseBasicKeys.contains(p.key)).toList();

    return LayoutBuilder(
      builder: (context, box) {
        // Short cards (phone in landscape) drop the spectrum view and
        // tighten every gap so the sliders stay reachable.
        final tight = box.maxHeight < 300;
        final gap = tight ? 4.0 : 6.0;
        return EffectCardShell(
          color: color,
          enabled: enabled,
          tintColor: const Color(0xFF1E1810),
          padding: EdgeInsets.fromLTRB(11, tight ? 8 : 10, 11, tight ? 6 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EffectPowerHeader(
                title: context.watch<LocaleController>().strings.noise,
                icon: Icons.noise_control_off_rounded,
                color: color,
                enabled: enabled,
                onToggle: onToggle,
                dense: tight,
                subtitle: v.profileLabel(bypassed: bypassed),
              ),
              SizedBox(height: tight ? 4 : 7),
              if (!tight) ...[
                NoiseModeToggle(
                  advanced: advanced,
                  onChanged: onAdvancedChanged,
                  onExpand: onOpenFullView,
                ),
                SizedBox(height: gap),
              ],
              if (!advanced && !tight) ...[
                SizedBox(
                  height: 56,
                  child: _SpectrumDisplay(
                    reduction: v.effective('reduction'),
                    voiceProtect: v.effective('voiceProtect'),
                    wind: v.effective('wind'),
                    hiss: v.effective('hiss'),
                    enabled: enabled && !bypassed,
                    bypassed: bypassed,
                  ),
                ),
                SizedBox(height: gap),
              ],
              if (!tight) ...[
                _AiSmartRow(
                  active: v.aiOn,
                  analysis: analysis,
                  onChanged: (val) =>
                      onKnobChanged('aiSmart', val ? 1.0 : 0.0),
                ),
                const SizedBox(height: 4),
              ],
              Expanded(
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: params.length,
                  separatorBuilder: (_, _) => SizedBox(height: tight ? 2 : 4),
                  itemBuilder: (_, i) {
                    final p = params[i];
                    final auto = v.isAutomated(p);
                    return NoiseSlider(
                      param: p,
                      value: v.effective(p.key),
                      display: '${(v.effective(p.key) * 100).round()} %',
                      automated: auto,
                      showSummary: !tight,
                      onChanged: auto
                          ? null
                          : (val) => onKnobChanged(p.key, val),
                    );
                  },
                ),
              ),
              SizedBox(height: tight ? 3 : 5),
              if (tight)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      EffectPillButton(
                        icon: isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        label: 'پێشبینین',
                        tooltip: canPreview
                            ? 'گوێگرتنی ڕاستەوخۆ لە گۆڕانکارییەکان'
                            : 'سەرەتا فایلێک بهێنە',
                        active: isPlaying,
                        enabled: canPreview,
                        color: AppTheme.noise,
                        dense: true,
                        iconOnly: true,
                        onTap: canPreview ? onPreviewToggle : null,
                      ),
                      const SizedBox(width: 5),
                      EffectPillButton(
                        icon: Icons.compare_arrows_rounded,
                        label: 'A/B',
                        tooltip:
                            'دەست لەسەر دابنێ بۆ گوێگرتن لە دەنگی ئەسڵی',
                        active: bypassed,
                        enabled: canPreview,
                        color: AppTheme.accent,
                        dense: true,
                        iconOnly: true,
                        onTapDown: canPreview
                            ? () => onBypassChanged(true)
                            : null,
                        onTapUp: canPreview
                            ? () => onBypassChanged(false)
                            : null,
                      ),
                      const SizedBox(width: 10),
                      NoiseModeToggle(
                        advanced: advanced,
                        onChanged: onAdvancedChanged,
                        onExpand: onOpenFullView,
                        inline: true,
                        aiActive: v.aiOn,
                        onAiChanged: (val) =>
                            onKnobChanged('aiSmart', val ? 1.0 : 0.0),
                      ),
                    ],
                  ),
                )
              else
                EffectMiniFooter(
                  color: color,
                  gainDb: settings.gainDb,
                  onGainChanged: onGainChanged,
                  isPlaying: isPlaying,
                  canPreview: canPreview,
                  onPreviewToggle: onPreviewToggle,
                  bypassed: bypassed,
                  onBypassChanged: onBypassChanged,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Basic / Advanced segmented control plus the expand-to-full-view button.
class NoiseModeToggle extends StatelessWidget {
  const NoiseModeToggle({
    super.key,
    required this.advanced,
    required this.onChanged,
    this.onExpand,
    this.aiActive,
    this.onAiChanged,
    this.inline = false,
  });

  final bool advanced;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onExpand;

  /// Inline sits in a header row, so it takes its natural width instead of
  /// stretching across the card.
  final bool inline;

  /// Short cards move AI Smart Mode into this row as an icon toggle instead of
  /// spending a whole row on it.
  final bool? aiActive;
  final ValueChanged<bool>? onAiChanged;

  @override
  Widget build(BuildContext context) {
    final ai = aiActive;
    final segments = Container(
      height: 26,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: AppTheme.trough,
        border: Border.all(color: AppTheme.borderSoft),
      ),
      child: Row(
        children: [
          _segment(
            label: 'سەرەتایی',
            icon: Icons.tune_rounded,
            selected: !advanced,
            iconOnly: inline,
            onTap: () => onChanged(false),
          ),
          _segment(
            label: 'ئەدفانس',
            icon: Icons.settings_input_component_rounded,
            selected: advanced,
            iconOnly: inline,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );

    return Row(
      mainAxisSize: inline ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (inline)
          SizedBox(width: 58, child: segments)
        else
          Expanded(child: segments),
        if (ai != null && onAiChanged != null) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: ai
                ? 'AI Smart Mode هەڵکراوە — ڕێکخستن خۆکار'
                : 'AI Smart Mode — ناسینەوەی خۆکاری نۆیس',
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onAiChanged!(!ai);
              },
              child: AnimatedContainer(
                duration: AppTheme.animFast,
                width: 28,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: ai
                      ? AppTheme.accent.withValues(alpha: 0.2)
                      : AppTheme.surfaceRaised,
                  border: Border.all(
                    color: ai
                        ? AppTheme.accent.withValues(alpha: 0.6)
                        : AppTheme.border,
                  ),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 13,
                  color: ai ? AppTheme.accent : AppTheme.textMuted,
                ),
              ),
            ),
          ),
        ],
        if (onExpand != null) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: 'کردنەوەی هەموو پارامیتەرەکان لە پەنجەرەیەکی گەورەدا',
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onExpand!();
              },
              child: Container(
                width: 28,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: AppTheme.surfaceRaised,
                  border: Border.all(color: AppTheme.border),
                ),
                child: Icon(
                  Icons.open_in_full_rounded,
                  size: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _segment({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    bool iconOnly = false,
  }) {
    final body = _segmentBody(
      label: label,
      icon: icon,
      selected: selected,
      onTap: onTap,
      iconOnly: iconOnly,
    );
    return Expanded(
      child: iconOnly ? Tooltip(message: label, child: body) : body,
    );
  }

  Widget _segmentBody({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    required bool iconOnly,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: AppTheme.animFast,
        curve: AppTheme.curve,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          color: selected
              ? AppTheme.noise.withValues(alpha: 0.22)
              : Colors.transparent,
          border: Border.all(
            color: selected
                ? AppTheme.noise.withValues(alpha: 0.55)
                : Colors.transparent,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: iconOnly ? 13 : 11,
                color: selected ? AppTheme.noise : AppTheme.textMuted,
              ),
              if (!iconOnly) ...[
                const SizedBox(width: 3),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? AppTheme.noise : AppTheme.textMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-size editor: every parameter visible at once, one column on a phone
/// and two on a tablet or desktop.
class NoiseAdvancedSheet extends StatelessWidget {
  const NoiseAdvancedSheet({
    super.key,
    required this.settings,
    required this.onToggle,
    required this.onKnobChanged,
    required this.onGainChanged,
    required this.isPlaying,
    required this.canPreview,
    required this.onPreviewToggle,
    required this.bypassed,
    required this.onBypassChanged,
    this.analysis,
  });

  final EffectModuleSettings settings;
  final ValueChanged<bool> onToggle;
  final void Function(String key, double value) onKnobChanged;
  final ValueChanged<double> onGainChanged;
  final bool isPlaying;
  final bool canPreview;
  final VoidCallback onPreviewToggle;
  final bool bypassed;
  final ValueChanged<bool> onBypassChanged;
  final Map<String, double>? analysis;

  @override
  Widget build(BuildContext context) {
    final v = _NoiseValues(settings, analysis);
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * 0.92;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Two columns as soon as there is room for two readable sliders.
            final twoColumns = constraints.maxWidth >= 620;
            final columnWidth = twoColumns
                ? (constraints.maxWidth - 40 - 14) / 2
                : constraints.maxWidth - 32;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _SheetHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _Header(
                          enabled: settings.enabled,
                          onToggle: onToggle,
                          subtitle: v.profileLabel(bypassed: bypassed),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.close_rounded, size: 20),
                        color: AppTheme.textMuted,
                        tooltip: 'داخستن',
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: twoColumns ? 130 : 96,
                          child: _SpectrumDisplay(
                            reduction: v.effective('reduction'),
                            voiceProtect: v.effective('voiceProtect'),
                            wind: v.effective('wind'),
                            hiss: v.effective('hiss'),
                            enabled: settings.enabled && !bypassed,
                            bypassed: bypassed,
                            expanded: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _AiSmartRow(
                          active: v.aiOn,
                          analysis: analysis,
                          onChanged: (val) =>
                              onKnobChanged('aiSmart', val ? 1.0 : 0.0),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 14,
                          runSpacing: 10,
                          children: [
                            for (final p in kNoiseParams)
                              SizedBox(
                                width: columnWidth,
                                child: NoiseSlider(
                                  param: p,
                                  value: v.effective(p.key),
                                  display:
                                      '${(v.effective(p.key) * 100).round()} %',
                                  automated: v.isAutomated(p),
                                  dense: false,
                                  onChanged: v.isAutomated(p)
                                      ? null
                                      : (val) => onKnobChanged(p.key, val),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceAlt,
                    border: Border(top: BorderSide(color: AppTheme.borderSoft)),
                  ),
                  child: _FooterBar(
                    gainDb: settings.gainDb,
                    onGainChanged: onGainChanged,
                    isPlaying: isPlaying,
                    canPreview: canPreview,
                    onPreviewToggle: onPreviewToggle,
                    bypassed: bypassed,
                    onBypassChanged: onBypassChanged,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 4,
      margin: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.border,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.enabled,
    required this.onToggle,
    required this.subtitle,
  }) : dense = false;

  final bool enabled;
  final ValueChanged<bool> onToggle;
  final String subtitle;

  /// Short cards show the title only; the profile line moves to the tooltip.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: LinearGradient(
              colors: [
                AppTheme.noise.withValues(alpha: enabled ? 0.9 : 0.3),
                AppTheme.noise.withValues(alpha: enabled ? 0.45 : 0.15),
              ],
            ),
            boxShadow: enabled
                ? AppTheme.softGlow(AppTheme.noise, alpha: 0.3)
                : null,
          ),
          child: const Icon(
            Icons.noise_aware_rounded,
            size: 15,
            color: Colors.white,
          ),
        ),
        SizedBox(width: dense ? 7 : 9),
        Expanded(child: dense ? _denseTitle() : _fullTitle()),
        _PowerSwitch(enabled: enabled, onToggle: onToggle),
      ],
    );
  }

  Widget _denseTitle() {
    return Tooltip(
      message: subtitle,
      child: Text(
        'لابردنی دەنگەدەنگ',
        style: TextStyle(
          color: AppTheme.noise,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _fullTitle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'لابردنی دەنگەدەنگ',
          style: TextStyle(
            color: AppTheme.noise,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
        AnimatedSwitcher(
          duration: AppTheme.animFast,
          child: Text(
            subtitle,
            key: ValueKey(subtitle),
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _PowerSwitch extends StatelessWidget {
  const _PowerSwitch({required this.enabled, required this.onToggle});

  final bool enabled;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: enabled ? 'کوژاندنەوەی پاککردنەوە' : 'هەڵکردنی پاککردنەوە',
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onToggle(!enabled);
        },
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          curve: AppTheme.curve,
          width: 46,
          height: 25,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            color: enabled
                ? AppTheme.noise.withValues(alpha: 0.26)
                : AppTheme.trough,
            border: Border.all(
              color: enabled
                  ? AppTheme.noise.withValues(alpha: 0.7)
                  : AppTheme.border,
            ),
          ),
          child: AnimatedAlign(
            duration: AppTheme.animFast,
            curve: AppTheme.curve,
            alignment: enabled ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 19,
              height: 19,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: enabled ? AppTheme.noise : AppTheme.textMuted,
                boxShadow: enabled
                    ? AppTheme.softGlow(AppTheme.noise, alpha: 0.55)
                    : null,
              ),
              child: Icon(
                Icons.power_settings_new_rounded,
                size: 12,
                color: enabled ? Colors.white : AppTheme.surface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Spectral view: the noise floor being removed versus the protected voice
/// band, the way a restoration plugin shows its work.
class _SpectrumDisplay extends StatelessWidget {
  const _SpectrumDisplay({
    required this.reduction,
    required this.voiceProtect,
    required this.wind,
    required this.hiss,
    required this.enabled,
    required this.bypassed,
    this.expanded = false,
  });

  final double reduction;
  final double voiceProtect;
  final double wind;
  final double hiss;
  final bool enabled;
  final bool bypassed;

  /// Full-view variant: taller, with frequency labels along the bottom.
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: expanded ? null : 74,
      child: Container(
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
                  tween: Tween(begin: 0, end: enabled ? 1 : 0.2),
                  duration: AppTheme.anim,
                  curve: AppTheme.curve,
                  builder: (context, intensity, _) => CustomPaint(
                    painter: _SpectrumPainter(
                      reduction: reduction,
                      voiceProtect: voiceProtect,
                      wind: wind,
                      hiss: hiss,
                      intensity: intensity,
                      labels: expanded,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 8,
                top: 5,
                child: Text(
                  bypassed ? 'A · بێ پاککردنەوە' : 'B · پاککراو',
                  style: TextStyle(
                    color: bypassed
                        ? AppTheme.textSecondary
                        : AppTheme.noise.withValues(alpha: 0.9),
                    fontSize: expanded ? 11 : 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: expanded ? 5 : null,
                bottom: expanded ? null : 4,
                child: Text(
                  'باندی دەنگی مرۆڤ پارێزراوە',
                  style: TextStyle(
                    color: AppTheme.success.withValues(alpha: 0.7),
                    fontSize: expanded ? 10 : 8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpectrumPainter extends CustomPainter {
  _SpectrumPainter({
    required this.reduction,
    required this.voiceProtect,
    required this.wind,
    required this.hiss,
    required this.intensity,
    this.labels = false,
  }) : isDark = AppTheme.palette.isDark;

  final double reduction;
  final double voiceProtect;
  final double wind;
  final double hiss;
  final double intensity;
  final bool labels;
  final bool isDark;

  /// Log frequency position (0..1) for 20Hz..20kHz.
  double _x(double hz) => (math.log(hz / 20) / math.log(1000)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final grid = Paint()
      ..color = AppTheme.border.withValues(alpha: 0.3)
      ..strokeWidth = 0.7;
    for (final hz in [100.0, 1000.0, 10000.0]) {
      final x = _x(hz) * w;
      canvas.drawLine(Offset(x, 0), Offset(x, h), grid);
    }
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(0, h * i / 3), Offset(w, h * i / 3), grid);
    }

    // Protected voice band.
    final voiceHi = 3800 + voiceProtect * 2400;
    final bandRect = Rect.fromLTRB(_x(180) * w, 0, _x(voiceHi) * w, h);
    canvas.drawRect(
      bandRect,
      Paint()
        ..color = AppTheme.success.withValues(
          alpha: 0.09 + voiceProtect * 0.1 * intensity,
        ),
    );
    canvas.drawRect(
      bandRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppTheme.success.withValues(alpha: 0.28 * intensity),
    );

    // Raw signal: voice hump plus a noise floor that rises at both ends.
    final raw = <Offset>[];
    final cleaned = <Offset>[];
    for (var px = 0; px <= w.toInt(); px++) {
      final t = px / math.max(1, w);
      final hz = 20 * math.pow(1000, t).toDouble();

      // Voice formant hump around 200Hz–3.5kHz.
      final voice = math.exp(-math.pow((t - 0.46) / 0.19, 2).toDouble()) * 0.72;
      // Noise floor: rumble at the bottom, hiss at the top.
      final rumble = math.exp(-math.pow(t / 0.16, 2).toDouble()) * 0.5;
      final hissFloor = 0.1 + math.pow(t, 2.4).toDouble() * 0.42;
      final floorAmp = rumble + hissFloor;

      final rawAmp = math.min(1.0, voice + floorAmp);
      raw.add(Offset(px.toDouble(), h - rawAmp * h * 0.82));

      // What survives: the floor gets pulled down, the voice band is kept.
      final inVoice = hz >= 180 && hz <= voiceHi;
      var keepFloor = 1 - reduction * 0.9;
      if (hz < 30 + wind * 165) keepFloor *= 1 - wind * 0.9;
      if (hz > 7000) keepFloor *= 1 - hiss * 0.85;
      if (inVoice) keepFloor += voiceProtect * 0.22;
      final cleanAmp = math.min(
        1.0,
        voice * (inVoice ? 1.0 : 1 - reduction * 0.2) +
            floorAmp * keepFloor.clamp(0.0, 1.0),
      );
      final lerped = rawAmp + (cleanAmp - rawAmp) * intensity;
      cleaned.add(Offset(px.toDouble(), h - lerped * h * 0.82));
    }

    // Removed area between the two curves.
    final removed = Path()..moveTo(raw.first.dx, raw.first.dy);
    for (final p in raw) {
      removed.lineTo(p.dx, p.dy);
    }
    for (final p in cleaned.reversed) {
      removed.lineTo(p.dx, p.dy);
    }
    removed.close();
    canvas.drawPath(
      removed,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.danger.withValues(alpha: 0.3 * intensity),
            AppTheme.danger.withValues(alpha: 0.06 * intensity),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    void stroke(List<Offset> pts, Color c, double width, {bool glow = false}) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      if (glow) {
        canvas.drawPath(
          path,
          Paint()
            ..color = c.withValues(alpha: 0.4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = width + 2.5
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }

    stroke(raw, AppTheme.textMuted.withValues(alpha: 0.5), 1.1);
    stroke(cleaned, AppTheme.noise, 1.9, glow: true);

    if (labels) {
      for (final entry in {
        '50': 50.0,
        '200': 200.0,
        '1k': 1000.0,
        '5k': 5000.0,
        '15k': 15000.0,
      }.entries) {
        final tp = TextPainter(
          text: TextSpan(
            text: entry.key,
            style: TextStyle(
              color: AppTheme.textMuted.withValues(alpha: 0.8),
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final x = (_x(entry.value) * w - tp.width / 2)
            .clamp(2.0, math.max(2.0, w - tp.width - 2))
            .toDouble();
        tp.paint(canvas, Offset(x, h - tp.height - 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SpectrumPainter old) =>
      old.reduction != reduction ||
      old.voiceProtect != voiceProtect ||
      old.wind != wind ||
      old.hiss != hiss ||
      old.intensity != intensity ||
      old.labels != labels ||
      old.isDark != isDark;
}

/// AI Smart Mode toggle with a short readout of what it detected.
class _AiSmartRow extends StatelessWidget {
  const _AiSmartRow({
    required this.active,
    required this.analysis,
    required this.onChanged,
  });

  final bool active;
  final Map<String, double>? analysis;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    String detail;
    if (!active) {
      detail = 'ڕێکخستنی دەستی — سلایدەرەکان ئازادن';
    } else if (a == null) {
      detail = 'شیکاری… فایلێک بهێنە بۆ ناسینەوەی نۆیس';
    } else {
      final tilt = a['tilt'] ?? 0;
      final rumble = a['rumble'] ?? 0;
      final kind = tilt > 0.6
          ? 'هیسی بەرزەفریکوێنسی'
          : rumble > 0.55
          ? 'زرمە و دەنگی با'
          : 'نۆیسی فراوان';
      detail = 'ناسراو: $kind — ڕێکخستن خۆکار';
    }

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!active);
      },
      child: AnimatedContainer(
        duration: AppTheme.animFast,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: active
              ? LinearGradient(
                  colors: [
                    AppTheme.accent.withValues(alpha: 0.2),
                    AppTheme.noise.withValues(alpha: 0.12),
                  ],
                )
              : null,
          color: active ? null : AppTheme.surfaceRaised,
          border: Border.all(
            color: active
                ? AppTheme.accent.withValues(alpha: 0.55)
                : AppTheme.borderSoft,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 14,
              color: active ? AppTheme.accent : AppTheme.textMuted,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'AI Smart Mode',
                    style: TextStyle(
                      color: active ? AppTheme.accent : AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    detail,
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 8.8,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: AppTheme.animFast,
              width: 34,
              height: 18,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                color: active
                    ? AppTheme.accent.withValues(alpha: 0.3)
                    : AppTheme.trough,
                border: Border.all(
                  color: active
                      ? AppTheme.accent.withValues(alpha: 0.6)
                      : AppTheme.border,
                ),
              ),
              child: AnimatedAlign(
                duration: AppTheme.animFast,
                curve: AppTheme.curve,
                alignment: active
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? AppTheme.accent : AppTheme.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slim slider with icon, bilingual label, numeric readout and inline help.
/// A null [onChanged] means AI Smart Mode owns this parameter.
class NoiseSlider extends StatelessWidget {
  const NoiseSlider({
    super.key,
    required this.param,
    required this.value,
    required this.display,
    required this.onChanged,
    this.automated = false,
    this.dense = true,
    this.showSummary = true,
  });

  final NoiseParam param;
  final double value;
  final String display;
  final ValueChanged<double>? onChanged;
  final bool automated;
  final bool dense;
  final bool showSummary;

  @override
  Widget build(BuildContext context) {
    return EffectParamSlider(
      title: param.title,
      icon: param.icon,
      value: value,
      display: display,
      color: AppTheme.noise,
      onChanged: onChanged,
      help: param.help,
      summary: param.summary,
      showSummary: showSummary,
      automated: automated,
      dense: dense,
    );
  }
}

/// Preview, A/B compare and output gain.
class _FooterBar extends StatelessWidget {
  const _FooterBar({
    required this.gainDb,
    required this.onGainChanged,
    required this.isPlaying,
    required this.canPreview,
    required this.onPreviewToggle,
    required this.bypassed,
    required this.onBypassChanged,
  });

  final double gainDb;
  final ValueChanged<double> onGainChanged;
  final bool isPlaying;
  final bool canPreview;
  final VoidCallback onPreviewToggle;
  final bool bypassed;
  final ValueChanged<bool> onBypassChanged;

  @override
  Widget build(BuildContext context) {
    final label = '${gainDb >= 0 ? '+' : ''}${gainDb.toStringAsFixed(0)} dB';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _PillButton(
                icon: isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                label: 'پێشبینین',
                tooltip: canPreview
                    ? 'گوێگرتنی ڕاستەوخۆ لە گۆڕانکارییەکان'
                    : 'سەرەتا فایلێک بهێنە',
                active: isPlaying,
                enabled: canPreview,
                color: AppTheme.noise,
                onTap: canPreview ? onPreviewToggle : null,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _PillButton(
                icon: Icons.compare_arrows_rounded,
                label: bypassed ? 'A ئەسڵی' : 'A/B بەراورد',
                tooltip:
                    'دەست لەسەر دابنێ بۆ گوێگرتن لە دەنگی ئەسڵی — '
                    'بەراوردی ڕاستەوخۆی پێش و دوای پاککردنەوە',
                active: bypassed,
                enabled: canPreview,
                color: AppTheme.accent,
                onTapDown: canPreview ? () => onBypassChanged(true) : null,
                onTapUp: canPreview ? () => onBypassChanged(false) : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Text(
              'Output',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 3,
                  activeTrackColor: AppTheme.noise.withValues(alpha: 0.8),
                  inactiveTrackColor: AppTheme.borderSoft,
                  thumbColor: Colors.white,
                  overlayColor: AppTheme.noise.withValues(alpha: 0.15),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 5.5,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 13,
                  ),
                ),
                child: SizedBox(
                  height: 30,
                  child: Slider(
                    value: gainDb.clamp(-24.0, 18.0),
                    min: -24,
                    max: 18,
                    onChanged: onGainChanged,
                  ),
                ),
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.active,
    required this.enabled,
    required this.color,
    this.onTap,
    this.onTapDown,
    this.onTapUp,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool active;
  final bool enabled;
  final Color color;
  final VoidCallback? onTap;
  final VoidCallback? onTapDown;
  final VoidCallback? onTapUp;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        onTapDown: onTapDown == null
            ? null
            : (_) {
                HapticFeedback.selectionClick();
                onTapDown!();
              },
        onTapUp: onTapUp == null ? null : (_) => onTapUp!(),
        onTapCancel: onTapUp,
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            color: active
                ? color.withValues(alpha: 0.22)
                : AppTheme.surfaceRaised,
            border: Border.all(
              color: active ? color.withValues(alpha: 0.6) : AppTheme.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: !enabled
                    ? AppTheme.textMuted
                    : active
                    ? color
                    : AppTheme.textPrimary,
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: !enabled
                        ? AppTheme.textMuted
                        : active
                        ? color
                        : AppTheme.textSecondary,
                    fontSize: 9.8,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
