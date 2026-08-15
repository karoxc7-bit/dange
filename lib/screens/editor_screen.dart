import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/editor_controller.dart';
import '../controllers/locale_controller.dart';
import '../controllers/theme_controller.dart';
import '../l10n/app_strings.dart';
import '../models/effect_settings.dart';
import '../models/quran_presets.dart';
import '../theme/app_theme.dart';
import '../widgets/effect_module.dart';
import '../widgets/glass_panel.dart';
import '../widgets/master_controls.dart';
import '../widgets/pro_vu_meter.dart';
import '../widgets/reverb_panel.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/waveform_panel.dart';

class EditorScreen extends StatelessWidget {
  const EditorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeController>();
    final c = context.watch<EditorController>();
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 640;
    final medium = size.width < 980;
    final mobileLandscape =
        size.width > size.height && size.height < 600 && size.width < 1200;
    final compact = narrow || mobileLandscape;
    final progress = c.duration.inMilliseconds == 0
        ? 0.0
        : (c.position.inMilliseconds / c.duration.inMilliseconds).clamp(
            0.0,
            1.0,
          );

    final modules = _buildModules(context, c, mobileLandscape: mobileLandscape);

    return Scaffold(
      body: Stack(
        children: [
          StudioBackdrop(
            child: SafeArea(
              child: Column(
                children: [
                  _TopBar(
                    controller: c,
                    compact: compact,
                    dense: mobileLandscape,
                  ),
                  // Landscape phones carry the presets inside the top bar so
                  // the console keeps only three rows.
                  if (!mobileLandscape)
                    _PresetRow(controller: c, compact: compact),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 8 : 12,
                        mobileLandscape ? 2 : 4,
                        compact ? 8 : 12,
                        mobileLandscape ? 4 : 12,
                      ),
                      child: mobileLandscape
                          ? _mobileLandscapeWorkspace(c, modules, progress)
                          : _standardWorkspace(
                              context,
                              c,
                              modules,
                              progress,
                              narrow: narrow,
                              medium: medium,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (c.isExporting) _ExportProgressOverlay(controller: c),
        ],
      ),
    );
  }

  Widget _waveform(
    EditorController c,
    double progress, {
    required bool compact,
  }) {
    return WaveformPanel(
      peaks: c.peaks,
      envelope: c.meterPeaks,
      progress: progress,
      fileName: c.fileName,
      position: c.position,
      duration: c.duration,
      onSeek: c.seekNormalized,
      compact: compact,
      isPlaying: c.isPlaying,
      getLivePosition: c.livePosition,
      volume: c.effects.master.volume,
      showTimeAndMeter: false,
      showZoomControls: false,
      zoom: c.waveformZoom,
      onZoomChanged: c.setWaveformZoom,
    );
  }

  Widget _master(
    BuildContext context,
    EditorController c, {
    required bool compact,
    bool dense = false,
  }) {
    return MasterControlsBar(
      master: c.effects.master,
      isBusy: c.isBusy,
      compact: compact,
      dense: dense,
      envelope: c.meterPeaks,
      duration: c.duration,
      isPlaying: c.isPlaying,
      getLivePosition: c.livePosition,
      onChanged: ({volume, pan, compression}) =>
          c.updateMaster(volume: volume, pan: pan, compression: compression),
      onExport: () {
        final format =
            context.read<LocaleController>().exportFormat.extension;
        c.exportAndShare(format: format);
      },
    );
  }

  Widget _mobileLandscapeWorkspace(
    EditorController c,
    List<Widget> modules,
    double progress,
  ) {
    // Console order, like a desktop DAW: full-width preview on top, the effect
    // rack in the middle, and the slim master / export strip at the bottom.
    return LayoutBuilder(
      builder: (context, box) {
        final waveHeight = (box.maxHeight * 0.30).clamp(80.0, 108.0);
        return Column(
          children: [
            SizedBox(
              height: waveHeight,
              child: _waveform(c, progress, compact: true),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _ModulesArea(
                modules: modules,
                horizontalScroll: true,
                mobileLandscape: true,
              ),
            ),
            const SizedBox(height: 6),
            _master(context, c, compact: true, dense: true),
          ],
        );
      },
    );
  }

  Widget _standardWorkspace(
    BuildContext context,
    EditorController c,
    List<Widget> modules,
    double progress, {
    required bool narrow,
    required bool medium,
  }) {
    return Column(
      children: [
        Expanded(
          flex: narrow ? 3 : 4,
          child: _waveform(c, progress, compact: narrow),
        ),
        SizedBox(height: narrow ? 8 : 10),
        Expanded(
          flex: 5,
          child: _ModulesArea(
            modules: modules,
            horizontalScroll: narrow || medium,
          ),
        ),
        SizedBox(height: narrow ? 8 : 10),
        _master(context, c, compact: narrow),
      ],
    );
  }

  List<Widget> _buildModules(
    BuildContext context,
    EditorController c, {
    bool mobileLandscape = false,
  }) {
    final t = context.watch<LocaleController>().strings;
    return [
      EffectModuleCard(
        index: 1,
        title: t.noise,
        color: AppTheme.noise,
        settings: c.effects.noise,
        dense: mobileLandscape,
        icon: Icons.noise_control_off_rounded,
        minDb: -60,
        maxDb: 0,
        faderWidth: mobileLandscape ? 64 : 78,
        knobLabels: {
          'reduction': t.noiseReduction,
          'voiceProtect': t.voiceProtect,
          'hiss': t.hissHum,
        },
        onToggle: (v) => c.updateNoise(enabled: v),
        onGainChanged: (v) => c.updateNoise(gainDb: v),
        onKnobChanged: (k, v) => c.updateNoise(knob: k, value: v),
      ),
      ReverbPanel(
        settings: c.effects.reverb,
        isPlaying: c.isPlaying,
        canPreview: c.hasFile,
        compact: mobileLandscape,
        onPreviewToggle: () => c.isPlaying ? c.pause() : c.play(),
        onToggle: (v) => c.updateReverb(enabled: v),
        onGainChanged: (v) => c.updateReverb(gainDb: v),
        onKnobChanged: (k, v) => c.updateReverb(knob: k, value: v),
      ),
      EffectModuleCard(
        index: 3,
        title: t.echo,
        color: AppTheme.echo,
        settings: c.effects.echo,
        dense: mobileLandscape,
        minDb: -24,
        maxDb: 18,
        knobLabels: {
          'feedback': t.feedback,
          'time': t.time,
          'level': t.level,
        },
        onToggle: (v) => c.updateEcho(enabled: v),
        onGainChanged: (v) => c.updateEcho(gainDb: v),
        onKnobChanged: (k, v) => c.updateEcho(knob: k, value: v),
      ),
      EffectModuleCard(
        index: 4,
        title: t.bass,
        color: AppTheme.bass,
        settings: c.effects.bass,
        dense: mobileLandscape,
        minDb: -18,
        maxDb: 18,
        knobLabels: {
          'lowMid': t.lowMid,
          'bassFreq': t.bassFreq,
          'bass': t.bassDepth,
        },
        onToggle: (v) => c.updateBass(enabled: v),
        onGainChanged: (v) => c.updateBass(gainDb: v),
        onKnobChanged: (k, v) => c.updateBass(knob: k, value: v),
      ),
      EffectModuleCard(
        index: 5,
        title: t.treble,
        color: AppTheme.treble,
        settings: c.effects.treble,
        dense: mobileLandscape,
        minDb: -18,
        maxDb: 18,
        knobLabels: {
          'highMid': t.highMid,
          'brilliance': t.brilliance,
        },
        onToggle: (v) => c.updateTreble(enabled: v),
        onGainChanged: (v) => c.updateTreble(gainDb: v),
        onKnobChanged: (k, v) => c.updateTreble(knob: k, value: v),
      ),
    ];
  }
}

class _ModulesArea extends StatefulWidget {
  const _ModulesArea({
    required this.modules,
    required this.horizontalScroll,
    this.mobileLandscape = false,
  });

  final List<Widget> modules;
  final bool horizontalScroll;
  final bool mobileLandscape;

  @override
  State<_ModulesArea> createState() => _ModulesAreaState();
}

class _ModulesAreaState extends State<_ModulesArea> {
  final _scroll = ScrollController();
  int _index = 0;

  static List<Color> get _colors => [
    AppTheme.noise,
    AppTheme.reverb,
    AppTheme.echo,
    AppTheme.bass,
    AppTheme.treble,
  ];

  static const _cardWidth = 240.0;

  /// A rack card stops being usable below this height, so on very short
  /// landscape screens the rack scrolls vertically instead of being squashed.
  static const _minCardHeight = 176.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final i = (_scroll.offset / (_cardWidth + 10)).round().clamp(
      0,
      widget.modules.length - 1,
    );
    if (i != _index) setState(() => _index = i);
  }

  Widget _horizontalList() {
    return ListView.separated(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      itemCount: widget.modules.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, i) =>
          SizedBox(width: _cardWidth, child: widget.modules[i]),
    );
  }

  Widget _rack() {
    if (!widget.mobileLandscape) return _horizontalList();
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxHeight >= _minCardHeight) return _horizontalList();
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: SizedBox(height: _minCardHeight, child: _horizontalList()),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.horizontalScroll) {
      return Row(
        children: [
          for (var i = 0; i < widget.modules.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: widget.modules[i]),
          ],
        ],
      );
    }

    // Mobile / tablet: swipe left–right between effect modules
    return Column(
      children: [
        if (!widget.mobileLandscape)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Icon(
                  Icons.swipe_rounded,
                  size: 16,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.watch<LocaleController>().strings.scrollEffectsHint,
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${_index + 1}/${widget.modules.length}',
                  style: TextStyle(
                    color: _colors[_index.clamp(0, _colors.length - 1)],
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        Expanded(child: _rack()),
        if (!widget.mobileLandscape) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(widget.modules.length, (i) {
              final active = i == _index;
              return GestureDetector(
                onTap: () {
                  _scroll.animateTo(
                    i * (_cardWidth + 10),
                    duration: AppTheme.anim,
                    curve: AppTheme.curve,
                  );
                },
                child: AnimatedContainer(
                  duration: AppTheme.animFast,
                  curve: AppTheme.curve,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 18 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: active ? _colors[i] : AppTheme.border,
                    boxShadow: active
                        ? AppTheme.softGlow(_colors[i], alpha: 0.5)
                        : null,
                  ),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

class _ExportProgressOverlay extends StatelessWidget {
  const _ExportProgressOverlay({required this.controller});

  final EditorController controller;

  String _fmt(Duration d) {
    final s = d.inSeconds.clamp(0, 99 * 3600);
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleController>().strings;
    final rem = controller.exportRemaining;
    final pct = (controller.exportProgress * 100).clamp(0, 100).round();
    final stage = controller.exportStageLabel;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: false,
        child: Container(
          color: Colors.black.withValues(alpha: 0.55),
          alignment: Alignment.center,
          child: Container(
            width: 420,
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.savingFormat(
                    context.watch<LocaleController>().exportFormat.label,
                  ),
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$stage  •  $pct%',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: controller.exportProgress > 0.01
                        ? controller.exportProgress
                        : null,
                    backgroundColor: AppTheme.surfaceAlt,
                    color: AppTheme.accent,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  rem == null
                      ? t.elapsed(_fmt(controller.exportElapsed))
                      : t.etaElapsed(
                          _fmt(rem),
                          _fmt(controller.exportElapsed),
                        ),
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (controller.exportStage == 'record')
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      t.webRealtimeNote,
                      style: TextStyle(
                        color: AppTheme.warning,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetRow extends StatelessWidget {
  const _PresetRow({required this.controller, required this.compact});

  final EditorController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 8 : 12, 8, compact ? 8 : 12, 0),
      child: Align(
        alignment: Alignment.centerRight,
        child: _EffectsMenuButton(controller: controller, dense: compact),
      ),
    );
  }
}

/// One entry point for studio effect chains instead of several preset chips.
class _EffectsMenuButton extends StatelessWidget {
  const _EffectsMenuButton({required this.controller, this.dense = false});

  final EditorController controller;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleController>().strings;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => showEffectsPicker(context, controller),
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 11 : 14,
            vertical: dense ? 5 : 8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: AppTheme.surface,
            border: Border.all(color: AppTheme.accent.withValues(alpha: 0.55)),
            boxShadow: AppTheme.softGlow(AppTheme.accent, alpha: 0.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tune_rounded,
                size: dense ? 15 : 17,
                color: AppTheme.accent,
              ),
              SizedBox(width: dense ? 5 : 7),
              Text(
                t.effects,
                style: TextStyle(
                  color: AppTheme.accent,
                  fontSize: dense ? 11 : 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: dense ? 4 : 6),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: dense ? 16 : 18,
                color: AppTheme.accent.withValues(alpha: 0.85),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showEffectsPicker(BuildContext context, EditorController controller) {
  final t = context.read<LocaleController>().strings;
  final size = MediaQuery.sizeOf(context);
  final landscape = size.width > size.height;
  final panelWidth = landscape
      ? (size.width * 0.48).clamp(280.0, 400.0)
      : (size.width * 0.88).clamp(260.0, 380.0);
  final compact = landscape && size.height < 560;

  Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: t.effects,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: AppTheme.anim,
      reverseTransitionDuration: AppTheme.animFast,
      pageBuilder: (ctx, animation, secondary) {
        final curved = CurvedAnimation(parent: animation, curve: AppTheme.curve);
        return Stack(
          fit: StackFit.expand,
          children: [
            // Tap outside to dismiss.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pop(ctx),
              child: const SizedBox.expand(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(1, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: SizedBox(
                  width: panelWidth,
                  height: double.infinity,
                  child: Material(
                    color: AppTheme.surface,
                    elevation: 18,
                    shadowColor: Colors.black,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(16),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _EffectsPickerSheet(
                      controller: controller,
                      compact: compact,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _EffectOption {
  const _EffectOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.preset,
    required this.label,
    required this.tags,
    required this.category,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final ProjectEffects Function() preset;
  final String label;
  final List<String> tags;
  final String category;
}

class _EffectsPickerSheet extends StatelessWidget {
  const _EffectsPickerSheet({
    required this.controller,
    this.compact = false,
  });

  final EditorController controller;
  final bool compact;

  List<_EffectOption> _effectsFor(AppStrings t) => [
        _EffectOption(
          id: 'quran',
          title: t.presetQuran,
          subtitle: t.presetQuranSub,
          icon: Icons.menu_book_rounded,
          color: AppTheme.reverb,
          preset: QuranPresets.quranRecitation,
          label: t.effectLabel(t.presetQuran),
          tags: [t.noise, t.reverb, t.audio],
          category: 'quran',
        ),
        _EffectOption(
          id: 'mosque',
          title: t.presetMosque,
          subtitle: t.presetMosqueSub,
          icon: Icons.home_work_rounded,
          color: const Color(0xFF5EEAD4),
          preset: QuranPresets.mosqueHall,
          label: t.effectLabel(t.presetMosque),
          tags: [t.reverb, t.echo],
          category: 'quran',
        ),
        _EffectOption(
          id: 'dome',
          title: t.presetDome,
          subtitle: t.presetDomeSub,
          icon: Icons.domain_rounded,
          color: const Color(0xFF818CF8),
          preset: QuranPresets.grandDome,
          label: t.effectLabel(t.presetDome),
          tags: [t.reverb, t.echo, t.bass],
          category: 'quran',
        ),
        _EffectOption(
          id: 'intimate',
          title: t.presetIntimate,
          subtitle: t.presetIntimateSub,
          icon: Icons.record_voice_over_rounded,
          color: AppTheme.waveform,
          preset: QuranPresets.intimateTilawah,
          label: t.effectLabel(t.presetIntimate),
          tags: [t.noise],
          category: 'quran',
        ),
        _EffectOption(
          id: 'clear',
          title: t.presetClear,
          subtitle: t.presetClearSub,
          icon: Icons.cleaning_services_rounded,
          color: AppTheme.noise,
          preset: QuranPresets.dryClear,
          label: t.effectLabel(t.presetClear),
          tags: [t.noise],
          category: 'quran',
        ),
        _EffectOption(
          id: 'nasheed',
          title: t.presetNasheed,
          subtitle: t.presetNasheedSub,
          icon: Icons.music_note_rounded,
          color: AppTheme.echo,
          preset: QuranPresets.nasheedChant,
          label: t.effectLabel(t.presetNasheed),
          tags: [t.reverb, t.echo, t.bass],
          category: 'nasheed',
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleController>().strings;
    final effects = _effectsFor(t);
    final quran = effects.where((e) => e.category == 'quran').toList();
    final nasheed = effects.where((e) => e.category == 'nasheed').toList();

    return ColoredBox(
      color: AppTheme.surface,
      child: SafeArea(
        left: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 10 : 12,
                compact ? 8 : 12,
                4,
                compact ? 6 : 8,
              ),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: compact ? 26 : 30,
                    decoration: BoxDecoration(
                      color: AppTheme.accent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: AppTheme.accent,
                    size: compact ? 18 : 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t.effects,
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: compact ? 14 : 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: t.close,
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      size: compact ? 18 : 20,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppTheme.border.withValues(alpha: 0.8)),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  compact ? 8 : 10,
                  compact ? 8 : 10,
                  compact ? 8 : 10,
                  16,
                ),
                children: [
                  _sectionLabel(t.categoryQuran),
                  SizedBox(height: compact ? 6 : 8),
                  for (final e in quran) _tile(e),
                  SizedBox(height: compact ? 8 : 12),
                  _sectionLabel(t.categoryNasheed),
                  SizedBox(height: compact ? 6 : 8),
                  for (final e in nasheed) _tile(e),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            color: AppTheme.border.withValues(alpha: 0.55),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            text,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: 1,
            color: AppTheme.border.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
  }

  Widget _tile(_EffectOption effect) {
    return _EffectPickerTile(
      option: effect,
      selected: controller.activePresetId == effect.id,
      busy: controller.isPreviewing,
      compact: compact,
      onTap: () {
        controller.applyPreset(
          effect.preset(),
          label: effect.label,
          presetId: effect.id,
        );
      },
    );
  }
}

class _EffectPickerTile extends StatefulWidget {
  const _EffectPickerTile({
    required this.option,
    required this.selected,
    required this.busy,
    required this.onTap,
    this.compact = false,
  });

  final _EffectOption option;
  final bool selected;
  final bool busy;
  final VoidCallback onTap;
  final bool compact;

  @override
  State<_EffectPickerTile> createState() => _EffectPickerTileState();
}

class _EffectPickerTileState extends State<_EffectPickerTile> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final option = widget.option;
    final active = widget.selected || _hovered || _pressed;
    final dense = widget.compact;

    return Padding(
      padding: EdgeInsets.only(bottom: dense ? 7 : 10),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.busy
              ? null
              : () {
                  widget.onTap();
                  Navigator.pop(context);
                },
          child: AnimatedScale(
            scale: _pressed ? 0.985 : 1.0,
            duration: AppTheme.animFast,
            child: AnimatedContainer(
              duration: AppTheme.animFast,
              curve: AppTheme.curve,
              padding: EdgeInsets.fromLTRB(
                dense ? 8 : 10,
                dense ? 8 : 11,
                dense ? 8 : 10,
                dense ? 8 : 11,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(dense ? 12 : 14),
                gradient: LinearGradient(
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                  colors: widget.selected
                      ? [
                          option.color.withValues(alpha: 0.22),
                          option.color.withValues(alpha: 0.08),
                          AppTheme.surfaceAlt,
                        ]
                      : [
                          AppTheme.surfaceAlt,
                          AppTheme.surfaceAlt.withValues(alpha: 0.85),
                        ],
                ),
                border: Border.all(
                  color: active
                      ? option.color
                          .withValues(alpha: widget.selected ? 0.75 : 0.4)
                      : AppTheme.border,
                  width: widget.selected ? 1.4 : 1,
                ),
                boxShadow: widget.selected
                    ? AppTheme.softGlow(option.color, alpha: 0.28)
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: dense ? 42 : 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          option.color,
                          option.color.withValues(alpha: 0.35),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: dense ? 8 : 10),
                  Container(
                    width: dense ? 36 : 44,
                    height: dense ? 36 : 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(dense ? 10 : 12),
                      color: option.color.withValues(alpha: 0.14),
                      border: Border.all(
                        color: option.color.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Icon(
                      option.icon,
                      color: option.color,
                      size: dense ? 18 : 22,
                    ),
                  ),
                  SizedBox(width: dense ? 8 : 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          option.title,
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: dense ? 12.5 : 14,
                            fontWeight: FontWeight.w800,
                          ),
                          textAlign: TextAlign.right,
                        ),
                        SizedBox(height: dense ? 2 : 3),
                        Text(
                          option.subtitle,
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: dense ? 10 : 11,
                            fontWeight: FontWeight.w500,
                            height: 1.2,
                          ),
                          textAlign: TextAlign.right,
                          maxLines: dense ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (!dense) ...[
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            alignment: WrapAlignment.end,
                            children: [
                              for (final tag in option.tags)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: option.color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                          option.color.withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: Text(
                                    tag,
                                    style: TextStyle(
                                      color:
                                          option.color.withValues(alpha: 0.95),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: dense ? 6 : 8),
                  if (widget.busy)
                    SizedBox(
                      width: dense ? 16 : 20,
                      height: dense ? 16 : 20,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (widget.selected)
                    Icon(Icons.check_circle_rounded,
                        color: option.color, size: dense ? 18 : 22)
                  else
                    Icon(
                      Icons.chevron_left_rounded,
                      color: AppTheme.textMuted.withValues(alpha: 0.75),
                      size: dense ? 18 : 22,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.controller,
    required this.compact,
    this.dense = false,
  });

  final EditorController controller;
  final bool compact;

  /// Mobile landscape: shrink the chrome so the racks keep their height.
  final bool dense;

  String _fmt(Duration d) {
    final total = d.inMilliseconds;
    if (total < 0) return '00:00';
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$m:$s';
    }
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleController>().strings;
    final trailingPad = dense ? 40.0 : 46.0;

    return GlassPanel(
      borderRadius: 0,
      blurSigma: 18,
      shadow: false,
      fill: AppTheme.glassFill,
      borderColor: AppTheme.glassBorder.withValues(alpha: 0.55),
      child: SizedBox(
        height: dense ? 48 : (compact ? 58 : 62),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(right: trailingPad),
                child: Row(
                  children: [
                if (compact)
                  IconButton(
                    tooltip: t.importTooltip,
                    onPressed: controller.importAudio,
                    icon: Icon(
                      Icons.folder_open_rounded,
                      size: dense ? 20 : 24,
                    ),
                    color: AppTheme.accent,
                    visualDensity: dense ? VisualDensity.compact : null,
                    constraints: dense
                        ? const BoxConstraints(minWidth: 34, minHeight: 34)
                        : null,
                    padding: dense ? const EdgeInsets.all(5) : null,
                  ),
                Flexible(
                  flex: dense ? 2 : 3,
                  child: Text(
                    t.appTitle,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: dense ? 13 : (compact ? 16 : 19),
                      letterSpacing: 0.3,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                _TopTimeChip(
                  label:
                      '${_fmt(controller.position)} / ${_fmt(controller.duration)}',
                  dense: dense,
                ),
                SizedBox(width: dense ? 6 : 8),
                WaveformZoomControls(
                  zoomLabel: controller.waveformZoomLabel,
                  canZoomOut: controller.waveformZoom >
                      EditorController.minWaveformZoom + 0.01,
                  canZoomIn: controller.waveformZoom <
                      EditorController.maxWaveformZoom - 0.01,
                  onZoomIn: controller.zoomWaveformIn,
                  onZoomOut: controller.zoomWaveformOut,
                  onFit: controller.zoomWaveformFit,
                  compact: dense || compact,
                ),
                SizedBox(width: dense ? 6 : 10),
                SizedBox(
                  width: dense ? 72 : (compact ? 88 : 110),
                  height: dense ? 22 : 28,
                  child: ProVuMeter(
                    envelope: controller.meterPeaks,
                    duration: controller.duration,
                    isPlaying: controller.isPlaying,
                    getPosition: controller.livePosition,
                    volume: controller.effects.master.volume,
                    width: dense ? 72 : (compact ? 88 : 110),
                    vertical: false,
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(width: 8),
                  _menu(t.file, controller.importAudio),
                  _menu(t.edit, () => showSettingsSheet(context)),
                  _menu(t.audio, null),
                  _menu(
                    t.effect,
                    () => showEffectsPicker(context, controller),
                  ),
                ],
                if (dense) ...[
                  const SizedBox(width: 8),
                  _EffectsMenuButton(controller: controller, dense: true),
                  const SizedBox(width: 6),
                ] else
                  const Spacer(),
                TransportControls(
                  isPlaying: controller.isPlaying,
                  enabled: controller.hasFile && !controller.isBusy,
                  onPlay: controller.play,
                  onPause: controller.pause,
                  onStop: controller.stop,
                  onImport: controller.importAudio,
                  loopEnabled: controller.loopEnabled,
                  onLoopChanged: controller.setLoop,
                  fxBypassed: controller.fxBypassed,
                  onFxBypassChanged: controller.setFxBypass,
                  compact: compact,
                  dense: dense,
                ),
              ],
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment.centerRight,
              child: SettingsIconButton(dense: dense),
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu(String label, VoidCallback? onTap) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppTheme.textSecondary,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size(0, 36),
      ),
      child: Text(label, style: const TextStyle(fontSize: 13)),
    );
  }
}

class _TopTimeChip extends StatelessWidget {
  const _TopTimeChip({required this.label, this.dense = false});

  final String label;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : 10,
        vertical: dense ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: AppTheme.glassFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.glassBorder),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: AppTheme.waveform,
          fontSize: dense ? 10.5 : 12,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
