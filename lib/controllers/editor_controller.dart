import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../models/effect_settings.dart';
import '../models/project_record.dart';
import '../models/quran_presets.dart';
import '../services/audio_player_service.dart';
import '../services/audio_processor.dart';
import '../services/native_file.dart' as native_file;
import '../services/project_database.dart';
import '../services/project_package.dart';
import '../services/web_audio_engine.dart';

class EditorController extends ChangeNotifier {
  EditorController({
    AudioPlayerService? player,
    AudioProcessor? processor,
    WebAudioEngine? webEngine,
    ProjectDatabase? projectDb,
  }) : _player = player ?? AudioPlayerService(),
       _processor = processor ?? AudioProcessor(),
       _web = webEngine ?? WebAudioEngine(),
       _projects = projectDb ?? ProjectDatabase() {
    effects = QuranPresets.tilawahStudio();

    if (kIsWeb) {
      _posSub = _web.positionStream.listen((pos) {
        position = pos;
        notifyListeners();
      });
      _playSub = _web.playingStream.listen((playing) {
        isPlaying = playing;
        if (!playing) position = _web.position;
        notifyListeners();
      });
    } else {
      _posSub = _player.positionStream.listen((pos) {
        position = pos;
        notifyListeners();
      });
      _durSub = _player.durationStream.listen((dur) {
        duration = dur ?? Duration.zero;
        notifyListeners();
      });
      _playSub = _player.playingStream.listen((playing) {
        isPlaying = playing;
        notifyListeners();
        if (!playing) _resumePeakRefineIfNeeded();
      });
    }
  }

  final AudioPlayerService _player;
  final AudioProcessor _processor;
  final WebAudioEngine _web;
  final ProjectDatabase _projects;

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<bool>? _playSub;
  Timer? _previewDebounce;
  Timer? _projectSaveDebounce;
  Timer? _peakDebounce;
  int _previewToken = 0;
  int _peakToken = 0;
  String? _pendingPeakPath;

  late ProjectEffects effects;
  String? filePath;
  String? fileName;
  Uint8List? fileBytes;
  List<double> peaks = [];

  /// Dense amplitude envelope (~100 Hz) for ProVuMeter.
  List<double> meterPeaks = [];
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  bool isPlaying = false;
  bool isBusy = false;
  bool isPreviewing = false;
  String? statusMessage;
  String? lastExportPath;
  bool isStreamingFile = false;
  bool noiseBypassed = false;
  bool noiseAdvanced = false;
  bool loopEnabled = false;

  /// Last FFmpeg-processed preview. Hold-to-bypass swaps back to [filePath].
  String? _wetPreviewPath;

  /// Hold-to-hear original: all FX off (settings preserved).
  bool fxBypassed = false;
  bool _bypassNoticeShown = false;
  String activePresetId = 'quran';
  bool isExporting = false;
  String exportStage = '';
  double exportProgress = 0.0;

  /// Active SQLite project (null = unsaved scratch session).
  int? currentProjectId;
  String? currentProjectName;
  List<ProjectRecord> savedProjects = const [];
  bool projectsReady = false;

  bool get projectsSupported => _projects.isSupported;
  bool get hasOpenProject => currentProjectId != null;

  /// Waveform horizontal zoom (1 = full track). Shared with the top bar.
  double waveformZoom = 1.0;
  static const double minWaveformZoom = 1.0;
  static const double maxWaveformZoom = 48.0;

  String get waveformZoomLabel => waveformZoom <= 1.05
      ? '١×'
      : '${waveformZoom.toStringAsFixed(waveformZoom >= 10 ? 0 : 1)}×';

  void zoomWaveformIn() => setWaveformZoom(waveformZoom * 1.55);

  void zoomWaveformOut() => setWaveformZoom(waveformZoom / 1.55);

  void zoomWaveformFit() => setWaveformZoom(1.0);

  void setWaveformZoom(double value) {
    final next = value.clamp(minWaveformZoom, maxWaveformZoom);
    if ((next - waveformZoom).abs() < 0.001) return;
    waveformZoom = next;
    notifyListeners();
  }

  DateTime? _exportStartedAt;
  Duration? _exportHintTotal;
  Timer? _exportUiTicker;

  bool get hasFile =>
      fileName != null && (filePath != null || fileBytes != null);
  bool get usesWebEngine => kIsWeb && _web.isAvailable;
  Duration get exportElapsed => _exportStartedAt == null
      ? Duration.zero
      : DateTime.now().difference(_exportStartedAt!);

  Duration? get exportRemaining {
    if (!isExporting) return null;
    final elapsed = exportElapsed;
    if (exportProgress > 0.02) {
      final totalMs = elapsed.inMilliseconds / exportProgress;
      final remMs = (totalMs - elapsed.inMilliseconds).round();
      if (remMs > 0 && remMs < 10 * 60 * 60 * 1000) {
        return Duration(milliseconds: remMs);
      }
    }
    if (_exportHintTotal != null) {
      final rem = _exportHintTotal! - elapsed;
      return rem.isNegative ? Duration.zero : rem;
    }
    return null;
  }

  String get exportStageLabel {
    return switch (exportStage) {
      'decode' => 'کردنەوەی دەنگ',
      'render' => 'پرۆسێسی ئێفێکت',
      'record' => 'تۆمارکردنی ڕاستەوخۆ',
      'encode' => 'دروستکردنی MP3',
      'save' => 'خەزنکردن',
      'native' => 'پرۆسێسی FFmpeg',
      _ => 'ئامادەکاری',
    };
  }

  Future<void> importAudio() async {
    // Web: JS picker — never copies 650MB into Dart (prevents tab crash).
    if (usesWebEngine) {
      await _loadViaWebPicker();
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        // Audio
        'wav', 'mp3', 'm4a', 'aac', 'flac', 'ogg', 'wma',
        // Video — only the audio track will be used
        'mp4', 'mov', 'webm', 'mkv', 'avi', 'm4v', '3gp', 'mpeg', 'mpg',
      ],
      withData: false,
    );
    if (result == null || result.files.isEmpty) return;
    await _loadPickedFile(result.files.single);
  }

  Future<void> _loadViaWebPicker() async {
    isBusy = true;
    statusMessage = 'هەڵبژاردنی فایل...';
    _bypassNoticeShown = false;
    notifyListeners();
    try {
      await stop();
      position = Duration.zero;
      final loaded = await _web.pickAndLoad();
      fileName = loaded.name;
      fileBytes = null;
      isStreamingFile = loaded.streaming;
      filePath = loaded.streaming
          ? 'stream://${loaded.name}'
          : 'memory://${loaded.name}';
      duration = loaded.duration;
      peaks = loaded.peaks;
      meterPeaks = loaded.envelope.isNotEmpty
          ? loaded.envelope
          : _buildMeterPeaks(peaks, duration);
      _web.applyLiveEffects(effects);
      final mb = (loaded.size / (1024 * 1024)).toStringAsFixed(0);
      if (loaded.fromVideo) {
        statusMessage = loaded.streaming
            ? 'دەنگ لە ڤیدیۆ (streaming ${mb}MB): ${loaded.name}'
            : 'دەنگ لە ڤیدیۆ ئامادەیە: ${loaded.name}';
      } else {
        statusMessage = loaded.streaming
            ? 'ئامادەیە (streaming ${mb}MB): ${loaded.name}'
            : 'ئامادەیە: ${loaded.name}';
      }
    } catch (e) {
      statusMessage = 'هەڵە لە بارکردن: $e';
      filePath = null;
      fileName = null;
      fileBytes = null;
      isStreamingFile = false;
      peaks = [];
      meterPeaks = [];
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> _loadPickedFile(PlatformFile file) async {
    isBusy = true;
    statusMessage = 'بارکردنی دەنگ...';
    notifyListeners();

    try {
      await stop();
      fileName = file.name;
      filePath = file.path;
      position = Duration.zero;
      isStreamingFile = false;
      fileBytes = null;

      final sizeBytes = file.size;
      if (sizeBytes > 100 * 1024 * 1024) {
        statusMessage =
            'فایلی گەورە (${(sizeBytes / (1024 * 1024)).round()}MB) — بارکردنی سووک...';
        notifyListeners();
      }

      var loadPath = await native_file.materializePickedPath(
        name: file.name,
        path: file.path,
        bytes: file.bytes,
      );
      var displayName = file.name;
      final fromVideo = _isVideoFileName(file.name);

      // Video → extract audio track only (never keep / play video frames).
      if (fromVideo && loadPath != null && _processor.isSupported) {
        statusMessage = 'دەرهێنانی دەنگ لە ڤیدیۆ (بەبێ وێنە)...';
        notifyListeners();
        final extracted = await _processor.extractAudioOnly(loadPath);
        if (!extracted.success || extracted.outputPath == null) {
          throw Exception(
            extracted.error ?? 'نەتوانرا دەنگ لە ڤیدیۆ دەربهێنرێت.',
          );
        }
        loadPath = extracted.outputPath;
        displayName =
            '${p.basenameWithoutExtension(file.name)}${p.extension(loadPath!)}';
        fileName = displayName;
      } else if (fromVideo && !_processor.isSupported) {
        throw Exception('بۆ هێنانی دەنگ لە ڤیدیۆ پێویستە FFmpeg بەردەست بێت.');
      }

      if (loadPath != null) {
        filePath = loadPath;
        await _player.loadFile(loadPath);
        duration = _player.player.duration ?? duration;
        peaks = List<double>.filled(64, 0.0);
        meterPeaks = _buildMeterPeaks(peaks, duration);
        await _player.setVolume(effects.master.volume.clamp(0.0, 1.0));
        statusMessage = fromVideo
            ? 'دەنگ لە ڤیدیۆ ئامادەیە: $displayName'
            : 'ئامادەیە: $displayName';
        isBusy = false;
        notifyListeners();
        if (sizeBytes < 200 * 1024 * 1024 || fromVideo) {
          unawaited(_refineNativePeaks(loadPath));
        }
        if (hasOpenProject) unawaited(saveCurrentProject());
        return;
      } else if (file.bytes != null && file.bytes!.isNotEmpty) {
        if (fromVideo) {
          throw Exception(
            'ڤیدیۆ پێویستی بە ڕێگای فایل هەیە بۆ دەرهێنانی دەنگ.',
          );
        }
        if (file.bytes!.lengthInBytes > 80 * 1024 * 1024) {
          throw Exception(
            'فایل زۆر گەورەیە بۆ بارکردنی ناوەڕۆک. ڕێگای فایل بەکاربهێنە.',
          );
        }
        fileBytes = file.bytes;
        filePath = 'memory://${file.name}';
        await _player.loadBytes(
          file.bytes!,
          contentType: _mimeForName(file.name),
        );
        duration = _player.player.duration ?? duration;
        peaks = _peaksFromBytes(file.bytes!);
        meterPeaks = _buildMeterPeaks(peaks, duration);
        statusMessage = 'ئامادەیە: ${file.name}';
        if (hasOpenProject) unawaited(saveCurrentProject());
      } else {
        throw Exception('هیچ ڕێگایەک بۆ خوێندنەوەی فایل نەدۆزرایەوە.');
      }
    } catch (e) {
      statusMessage = 'هەڵە لە بارکردن: $e';
      filePath = null;
      fileName = null;
      fileBytes = null;
      peaks = [];
      meterPeaks = [];
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  /// Waveform decode waits until playback is idle so FFmpeg doesn't starve
  /// ExoPlayer / AVPlayer right after import.
  void _schedulePeakRefine(String path) {
    _pendingPeakPath = path;
    _peakDebounce?.cancel();
    _peakDebounce = Timer(const Duration(milliseconds: 200), () {
      unawaited(_refineNativePeaks(path));
    });
  }

  Future<void> _refineNativePeaks(String path) async {
    final token = ++_peakToken;
    try {
      final extracted = await _processor.extractWaveformPeaks(path);
      if (token != _peakToken || filePath != path) return;
      peaks = extracted;
      meterPeaks = _buildMeterPeaks(peaks, duration);
      _pendingPeakPath = null;
      notifyListeners();
    } catch (_) {
      // Keep placeholder peaks — playback already works.
    }
  }

  Future<void> play() async {
    if (!hasFile) return;
    if (usesWebEngine) {
      await _web.play();
      isPlaying = true;
      notifyListeners();
      _watchBypassNotice();
      return;
    }
    isPlaying = true;
    notifyListeners();
    await _player.play();
  }

  /// Safari can drop the FX graph mid-playback; tell the user once it happens.
  void _watchBypassNotice() {
    if (_bypassNoticeShown) return;
    Timer(const Duration(seconds: 4), () {
      if (_bypassNoticeShown || !usesWebEngine || !_web.isGraphBypassed) return;
      _bypassNoticeShown = true;
      statusMessage =
          'ئەم وێبگەڕە ئێفێکتی ڕاستەوخۆ نادات — دەنگ ساکار لێدەدرێت. '
          'ئێفێکتەکان لە کاتی خەزنکردندا جێبەجێ دەکرێن.';
      notifyListeners();
    });
  }

  Future<void> pause() async {
    if (usesWebEngine) {
      _web.pause();
      isPlaying = false;
      position = _web.position;
      notifyListeners();
      _resumePeakRefineIfNeeded();
      return;
    }
    await _player.pause();
    _resumePeakRefineIfNeeded();
  }

  Future<void> stop() async {
    if (usesWebEngine) {
      _web.stop();
      isPlaying = false;
      position = Duration.zero;
      notifyListeners();
      _resumePeakRefineIfNeeded();
      return;
    }
    try {
      await _player.stop();
    } catch (e) {
      debugPrint('stop ignored: $e');
    }
    isPlaying = false;
    position = Duration.zero;
    notifyListeners();
    _resumePeakRefineIfNeeded();
  }

  void _resumePeakRefineIfNeeded() {
    final path = _pendingPeakPath;
    if (path == null || isPlaying) return;
    _schedulePeakRefine(path);
  }

  /// Accurate clock for VU meters (web uses AudioContext time).
  Duration livePosition() {
    if (usesWebEngine) return _web.position;
    return _player.player.position;
  }

  Future<void> seekNormalized(double t) async {
    if (duration == Duration.zero) return;
    final ms = (duration.inMilliseconds * t.clamp(0.0, 1.0)).round();
    final pos = Duration(milliseconds: ms);
    if (usesWebEngine) {
      _web.seek(pos);
      position = pos;
      notifyListeners();
      return;
    }
    await _player.seek(pos);
  }

  void applyPreset(
    ProjectEffects preset, {
    required String label,
    String? presetId,
  }) {
    effects = preset;
    if (presetId != null) activePresetId = presetId;
    _onEffectsChanged();
    statusMessage = 'پرێسێت: $label';
    notifyListeners();
  }

  void updateNoise({
    bool? enabled,
    double? gainDb,
    String? knob,
    double? value,
  }) {
    effects.noise = _patch(effects.noise, enabled, gainDb, knob, value);
    _onEffectsChanged();
  }

  /// Seamless loop — when on, playback restarts at the end instead of stopping.
  void setLoop(bool value) {
    if (loopEnabled == value) return;
    loopEnabled = value;
    if (usesWebEngine) {
      _web.setLoop(value);
    } else {
      unawaited(_player.setLoop(value));
    }
    statusMessage = value ? 'لوپ هەڵکرا — دووبارە دەبێتەوە' : 'لوپ کوژایەوە';
    notifyListeners();
  }

  /// Hold: original file with no FX. Release: last processed preview.
  /// Knob values are never lost.
  void setFxBypass(bool value) {
    if (fxBypassed == value) return;
    fxBypassed = value;
    if (usesWebEngine) {
      _web.setFxBypass(value);
      statusMessage = value
          ? 'بێ فلتەر: دەنگی ئەسڵی'
          : 'ئێفێکتەکان گەڕانەوە';
      notifyListeners();
      return;
    }
    notifyListeners();
    unawaited(_nativeFxBypass(value));
  }

  Future<void> _nativeFxBypass(bool on) async {
    if (filePath == null || filePath!.startsWith('memory:')) {
      statusMessage = on
          ? 'بێ فلتەر — پێشبینینی ئێفێکت لەم فایلەدا بەردەست نییە'
          : statusMessage;
      notifyListeners();
      return;
    }
    final target = on ? filePath : (_wetPreviewPath ?? filePath);
    if (target == null) return;
    try {
      await _swapPlaybackTo(target);
      if (fxBypassed != on) {
        final next = fxBypassed ? filePath : (_wetPreviewPath ?? filePath);
        if (next != null) await _swapPlaybackTo(next);
        return;
      }
      statusMessage = on
          ? 'بێ فلتەر: دەنگی ئەسڵی'
          : (_wetPreviewPath == null
                ? 'هێشتا پێشبینینی ئێفێکت ئامادە نییە'
                : 'ئێفێکتەکان گەڕانەوە');
    } catch (e) {
      statusMessage = 'نەتوانرا دەنگی ئەسڵی بگەڕێنرێتەوە';
    }
    notifyListeners();
  }

  Future<void> _swapPlaybackTo(String path) async {
    final wasPlaying = isPlaying;
    final pos = livePosition();
    await _player.loadFile(path);
    await _player.setVolume(effects.master.volume.clamp(0.0, 1.0));
    await _player.seek(pos);
    if (wasPlaying) await _player.play();
  }

  /// A/B comparison: mutes the whole noise-cancellation stage while the user
  /// holds the compare button, without losing any of their settings.
  void setNoiseBypass(bool value) {
    if (noiseBypassed == value) return;
    noiseBypassed = value;
    _onEffectsChanged();
  }

  /// Basic shows the three everyday controls; advanced exposes all eight.
  void setNoiseAdvanced(bool value) {
    if (noiseAdvanced == value) return;
    noiseAdvanced = value;
    notifyListeners();
  }

  /// AI Smart Mode readout from the web engine (null on native / no file).
  Map<String, double>? noiseAnalysis() {
    if (!usesWebEngine || !hasFile) return null;
    return _web.noiseAnalysis();
  }

  void updateReverb({
    bool? enabled,
    double? gainDb,
    String? knob,
    double? value,
  }) {
    effects.reverb = _patch(effects.reverb, enabled, gainDb, knob, value);
    _onEffectsChanged();
  }

  void updateEcho({
    bool? enabled,
    double? gainDb,
    String? knob,
    double? value,
  }) {
    effects.echo = _patch(effects.echo, enabled, gainDb, knob, value);
    _onEffectsChanged();
  }

  void updateBass({
    bool? enabled,
    double? gainDb,
    String? knob,
    double? value,
  }) {
    effects.bass = _patch(effects.bass, enabled, gainDb, knob, value);
    _onEffectsChanged();
  }

  void updateTreble({
    bool? enabled,
    double? gainDb,
    String? knob,
    double? value,
  }) {
    effects.treble = _patch(effects.treble, enabled, gainDb, knob, value);
    _onEffectsChanged();
  }

  void updateMaster({double? volume, double? pan, double? compression}) {
    effects.master = effects.master.copyWith(
      volume: volume,
      pan: pan,
      compression: compression,
    );
    if (!usesWebEngine && volume != null) {
      unawaited(_player.setVolume(volume.clamp(0.0, 1.0)));
    }
    _onEffectsChanged();
  }

  void _onEffectsChanged() {
    notifyListeners();
    _pushEffectsLive();
    _scheduleProjectAutosave();
  }

  Future<void> initProjects() async {
    try {
      await _projects.init();
      if (_projects.isSupported) {
        savedProjects = await _projects.listProjects();
      }
    } catch (e) {
      debugPrint('initProjects failed: $e');
    }
    projectsReady = true;
    notifyListeners();
  }

  /// Retry SQLite open (useful after plugin registration / desktop FFI).
  Future<bool> ensureProjectsReady() async {
    final ok = await _projects.ensureReady();
    if (ok) {
      savedProjects = await _projects.listProjects();
    }
    notifyListeners();
    return ok;
  }

  Future<void> refreshProjects() async {
    final ok = await _projects.ensureReady();
    if (!ok) {
      savedProjects = const [];
      notifyListeners();
      return;
    }
    try {
      savedProjects = await _projects.listProjects();
    } catch (e) {
      debugPrint('refreshProjects failed: $e');
      savedProjects = const [];
    }
    notifyListeners();
  }

  /// Clears the console and creates a fresh SQLite project row.
  Future<void> createNewProject({String? name}) async {
    final ready = await ensureProjectsReady();
    if (!ready) {
      statusMessage = 'خەزنکردنی پرۆژە لەم پلاتفۆرمەدا بەردەست نییە.';
      notifyListeners();
      return;
    }
    isBusy = true;
    statusMessage = 'دروستکردنی پرۆژەی نوێ...';
    notifyListeners();
    try {
      await stop();
      await _clearSessionMedia();
      effects = QuranPresets.tilawahStudio();
      activePresetId = 'quran';
      noiseBypassed = false;
      fxBypassed = false;
      waveformZoom = 1.0;

      final projectName = (name == null || name.trim().isEmpty)
          ? _defaultProjectName()
          : name.trim();
      final created = await _projects.createProject(
        name: projectName,
        effectsJson: EffectsCodec.encode(effects),
        presetId: activePresetId,
      );
      currentProjectId = created.id;
      currentProjectName = created.name;
      await refreshProjects();
      statusMessage = 'پرۆژەی نوێ: $projectName';
    } catch (e) {
      statusMessage = 'هەڵە لە دروستکردنی پرۆژە: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  /// Persist name, effects and (if present) audio into SQLite + app storage.
  Future<void> saveCurrentProject({String? name}) async {
    final ready = await ensureProjectsReady();
    if (!ready) {
      statusMessage = 'خەزنکردنی پرۆژە لەم پلاتفۆرمەدا بەردەست نییە.';
      notifyListeners();
      return;
    }
    isBusy = true;
    statusMessage = 'خەزنکردنی پرۆژە...';
    notifyListeners();
    try {
      if (currentProjectId == null) {
        await createNewProject(name: name);
        if (currentProjectId == null) return;
      }
      final id = currentProjectId!;
      var existing = await _projects.getProject(id);
      if (existing == null) {
        throw StateError('پرۆژە نەدۆزرایەوە');
      }

      final nextName = (name != null && name.trim().isNotEmpty)
          ? name.trim()
          : (currentProjectName ?? existing.name);

      String? audioPath = existing.audioPath;
      String? sourceName = existing.sourceFileName ?? fileName;

      if (hasFile) {
        if (filePath != null &&
            !filePath!.startsWith('memory:') &&
            !filePath!.startsWith('stream:')) {
          audioPath = await _projects.storeAudioFile(
            projectId: id,
            sourcePath: filePath!,
            fileName: fileName ?? 'audio.wav',
          );
          filePath = audioPath;
          sourceName = fileName ?? sourceName;
        } else if (fileBytes != null && fileBytes!.isNotEmpty) {
          audioPath = await _projects.storeAudioBytes(
            projectId: id,
            bytes: fileBytes!,
            fileName: fileName ?? 'audio.wav',
          );
          filePath = audioPath;
          fileBytes = null;
          sourceName = fileName ?? sourceName;
        }
      }

      final updated = existing.copyWith(
        name: nextName,
        sourceFileName: sourceName,
        audioPath: audioPath,
        effectsJson: EffectsCodec.encode(effects),
        presetId: activePresetId,
        updatedAt: DateTime.now(),
      );
      await _projects.updateProject(updated);
      currentProjectName = nextName;
      await refreshProjects();
      statusMessage = 'پرۆژە خەزنکرا: $nextName';
    } catch (e) {
      statusMessage = 'هەڵە لە خەزنکردنی پرۆژە: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> openProject(int id) async {
    if (!_projects.isSupported) return;
    isBusy = true;
    statusMessage = 'کردنەوەی پرۆژە...';
    notifyListeners();
    try {
      final record = await _projects.getProject(id);
      if (record == null) {
        throw StateError('پرۆژە نەدۆزرایەوە');
      }
      await stop();
      await _clearSessionMedia();

      effects = EffectsCodec.decode(record.effectsJson);
      activePresetId = record.presetId ?? activePresetId;
      currentProjectId = record.id;
      currentProjectName = record.name;
      noiseBypassed = false;
      fxBypassed = false;
      waveformZoom = 1.0;

      if (record.audioPath != null && record.audioPath!.isNotEmpty) {
        final path = record.audioPath!;
        final exists = await _fileExists(path);
        if (!exists) {
          statusMessage = 'فایلی دەنگ نەماوە — تەنها ڕێکخستنەکان بارکران.';
        } else {
          filePath = path;
          fileName = record.sourceFileName ?? p.basename(path);
          await _player.loadFile(path);
          duration = _player.player.duration ?? Duration.zero;
          peaks = List<double>.filled(64, 0.0);
          meterPeaks = _buildMeterPeaks(peaks, duration);
          await _player.setVolume(effects.master.volume.clamp(0.0, 1.0));
          _pushEffectsLive();
          unawaited(_refineNativePeaks(path));
          statusMessage = 'پرۆژە کرایەوە: ${record.name}';
        }
      } else {
        statusMessage = 'پرۆژە کرایەوە (بێ فایل): ${record.name}';
      }
      await refreshProjects();
    } catch (e) {
      statusMessage = 'هەڵە لە کردنەوەی پرۆژە: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> deleteProject(int id) async {
    if (!_projects.isSupported) return;
    try {
      await _projects.deleteProject(id);
      if (currentProjectId == id) {
        currentProjectId = null;
        currentProjectName = null;
      }
      await refreshProjects();
      statusMessage = 'پرۆژە سڕایەوە';
    } catch (e) {
      statusMessage = 'هەڵە لە سڕینەوە: $e';
    }
    notifyListeners();
  }

  Future<void> renameCurrentProject(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || currentProjectId == null) return;
    currentProjectName = trimmed;
    await saveCurrentProject(name: trimmed);
  }

  /// Export a full project package (`.dang` = effects + audio), not just MP3/WAV.
  Future<void> exportProjectPackage({int? projectId}) async {
    if (!_projects.isSupported) {
      statusMessage = 'ئێکسپۆرتی پرۆژە لەم پلاتفۆرمەدا بەردەست نییە.';
      notifyListeners();
      return;
    }

    isBusy = true;
    statusMessage = 'ئامادەکردنی پاکێجی پرۆژە...';
    notifyListeners();

    try {
      final id = projectId ?? currentProjectId;
      if (id == null) {
        await saveCurrentProject();
      }
      final targetId = projectId ?? currentProjectId;
      if (targetId == null) {
        throw StateError('هیچ پرۆژەیەک بۆ ئێکسپۆرت نییە');
      }

      // Persist latest knobs if exporting the open project.
      if (currentProjectId == targetId) {
        await saveCurrentProject();
      }

      final record = await _projects.getProject(targetId);
      if (record == null) {
        throw StateError('پرۆژە نەدۆزرایەوە');
      }

      final packagePath = await ProjectPackage.buildFile(
        project: record,
        audioAbsolutePath: record.audioPath,
      );
      final bytes = await native_file.readFileBytes(packagePath);
      final outName =
          '${record.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}'
          '.${ProjectPackage.extension}';

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'ئێکسپۆرتی پرۆژە (.dang)',
        fileName: outName,
        type: FileType.custom,
        allowedExtensions: const [
          ProjectPackage.extension,
          ProjectPackage.legacyExtension,
          'zip',
        ],
        bytes: bytes,
      );

      if (savedPath != null && savedPath.isNotEmpty) {
        if (native_file.canUseNativeFiles) {
          await native_file.writeAbsolutePath(savedPath, bytes);
        }
        lastExportPath = savedPath;
        statusMessage = 'پرۆژە ئێکسپۆرت کرا: $savedPath';
      } else {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile(
                packagePath,
                mimeType: ProjectPackage.mimeType,
                name: outName,
              ),
            ],
            text: 'دەنگسازی پڕۆ — ${record.name}',
          ),
        );
        lastExportPath = packagePath;
        statusMessage = 'پرۆژە ئامادەیە بۆ شەیر: $outName';
      }
    } catch (e) {
      statusMessage = 'هەڵە لە ئێکسپۆرتی پرۆژە: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  /// Import a `.dang` package into SQLite and open it.
  Future<void> importProjectPackage() async {
    if (!_projects.isSupported) {
      statusMessage = 'هاوردەکردنی پرۆژە لەم پلاتفۆرمەدا بەردەست نییە.';
      notifyListeners();
      return;
    }

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        ProjectPackage.extension,
        ProjectPackage.legacyExtension,
        'zip',
      ],
      withData: false,
    );
    if (picked == null || picked.files.isEmpty) return;

    isBusy = true;
    statusMessage = 'هاوردەکردنی پرۆژە...';
    notifyListeners();

    try {
      final file = picked.files.single;
      final path = await native_file.materializePickedPath(
        name: file.name,
        path: file.path,
        bytes: file.bytes,
      );
      if (path == null) {
        throw StateError('ڕێگای فایل نەدۆزرایەوە');
      }

      final unpacked = await ProjectPackage.unpack(path);
      final created = await _projects.createProject(
        name: unpacked.name,
        effectsJson: unpacked.effectsJson,
        presetId: unpacked.presetId,
      );

      String? audioPath;
      if (unpacked.audioPath != null) {
        audioPath = await _projects.storeAudioFile(
          projectId: created.id,
          sourcePath: unpacked.audioPath!,
          fileName: unpacked.sourceFileName ?? p.basename(unpacked.audioPath!),
        );
      }

      final updated = created.copyWith(
        sourceFileName: unpacked.sourceFileName,
        audioPath: audioPath,
        updatedAt: DateTime.now(),
      );
      await _projects.updateProject(updated);
      await openProject(created.id);
      statusMessage = 'پرۆژە هاوردە کرا: ${unpacked.name}';
    } catch (e) {
      statusMessage = 'هەڵە لە هاوردەکردنی پرۆژە: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  void _scheduleProjectAutosave() {
    if (currentProjectId == null || !_projects.isSupported) return;
    _projectSaveDebounce?.cancel();
    _projectSaveDebounce = Timer(const Duration(milliseconds: 900), () {
      unawaited(_autosaveEffectsOnly());
    });
  }

  Future<void> _autosaveEffectsOnly() async {
    final id = currentProjectId;
    if (id == null || !_projects.isSupported) return;
    try {
      final existing = await _projects.getProject(id);
      if (existing == null) return;
      await _projects.updateProject(
        existing.copyWith(
          effectsJson: EffectsCodec.encode(effects),
          presetId: activePresetId,
          name: currentProjectName ?? existing.name,
          updatedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      debugPrint('autosave failed: $e');
    }
  }

  Future<void> _clearSessionMedia() async {
    filePath = null;
    fileName = null;
    fileBytes = null;
    peaks = [];
    meterPeaks = [];
    position = Duration.zero;
    duration = Duration.zero;
    isStreamingFile = false;
    _wetPreviewPath = null;
    fxBypassed = false;
  }

  String _defaultProjectName() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final h = now.hour.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    return 'Project $m/$d $h:$min';
  }

  Future<bool> _fileExists(String path) async {
    if (!native_file.canUseNativeFiles) return false;
    return native_file.fileExists(path);
  }

  /// Effects as they should sound right now — honours the A/B bypass button.
  /// Exports always use [effects] so a held compare never leaks into a save.
  ProjectEffects get previewEffects {
    if (!noiseBypassed) return effects;
    final copy = effects.copy();
    copy.noise.enabled = false;
    return copy;
  }

  void _pushEffectsLive() {
    if (!hasFile) return;
    if (usesWebEngine) {
      _web.applyEffects(previewEffects);
      if (noiseBypassed) {
        statusMessage = 'بەراورد: دەنگی ئەسڵی (بێ پاککردنەوە)';
        return;
      }
      if (effects.noise.enabled && isPlaying) {
        statusMessage = 'پاککردنەوە ڕاستەوخۆ — بۆ پاککردنەوەی قووڵتر بوەستێنە';
      } else {
        statusMessage = 'ئێفێکتەکان ڕاستەوخۆ جێبەجێکران';
      }
      return;
    }
    _scheduleMobilePreview();
  }

  void _scheduleMobilePreview() {
    if (!_processor.isSupported ||
        filePath == null ||
        filePath!.startsWith('memory:')) {
      return;
    }
    _previewDebounce?.cancel();
    // Longer files need more debounce so FFmpeg isn't spammed while turning knobs.
    final ms = duration.inMinutes >= 20
        ? 1400
        : duration.inMinutes >= 5
        ? 900
        : 550;
    _previewDebounce = Timer(Duration(milliseconds: ms), () {
      unawaited(_renderMobilePreview());
    });
  }

  Future<void> _renderMobilePreview() async {
    if (filePath == null || filePath!.startsWith('memory:')) return;
    final token = ++_previewToken;
    isPreviewing = true;
    statusMessage = 'پرۆسێسی پێشبینین (FFmpeg)...';
    notifyListeners();

    try {
      final result = await _processor.render(
        inputPath: filePath!,
        effects: previewEffects,
        format: 'wav',
      );
      if (token != _previewToken) return;
      if (!result.success || result.outputPath == null) {
        statusMessage = result.error ?? 'پێشبینین سەرکەوتوو نەبوو';
        return;
      }

      _wetPreviewPath = result.outputPath;
      if (fxBypassed) {
        statusMessage = 'پێشبینین ئامادەیە — بەردە بۆ گوێگرتن لە ئێفێکت';
        return;
      }
      await _swapPlaybackTo(result.outputPath!);
      statusMessage = 'پێشبینین ئامادەیە — گوێ لە ئێفێکتەکان بگرە';
    } catch (e) {
      statusMessage = 'هەڵەی پێشبینین: $e';
    } finally {
      if (token == _previewToken) {
        isPreviewing = false;
        notifyListeners();
      }
    }
  }

  EffectModuleSettings _patch(
    EffectModuleSettings src,
    bool? enabled,
    double? gainDb,
    String? knob,
    double? value,
  ) {
    final next = src.copyWith(
      enabled: enabled,
      gainDb: gainDb,
      knobs: Map<String, double>.from(src.knobs),
    );
    if (knob != null && value != null) {
      next.knobs[knob] = value.clamp(0.0, 1.0);
    }
    return next;
  }

  void _startExportTracking({Duration? hintTotal}) {
    isExporting = true;
    exportStage = 'start';
    exportProgress = 0.0;
    _exportStartedAt = DateTime.now();
    _exportHintTotal = hintTotal;
    _exportUiTicker?.cancel();
    _exportUiTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isExporting) notifyListeners();
    });
  }

  void _updateExportTracking({
    required String stage,
    required double progress,
    Duration? hintTotal,
  }) {
    exportStage = stage;
    exportProgress = progress.clamp(0.0, 1.0);
    if (hintTotal != null) _exportHintTotal = hintTotal;
    notifyListeners();
  }

  void _stopExportTracking() {
    isExporting = false;
    exportStage = '';
    exportProgress = 0.0;
    _exportStartedAt = null;
    _exportHintTotal = null;
    _exportUiTicker?.cancel();
    _exportUiTicker = null;
  }

  double _overallProgressFromWebStage(String stage, double stageProgress) {
    final p = stageProgress.clamp(0.0, 1.0);
    return switch (stage) {
      'decode' => 0.05 + p * 0.10,
      'render' => 0.15 + p * 0.55,
      'record' => 0.10 + p * 0.75,
      'encode' => 0.72 + p * 0.25,
      'save' => 0.98,
      _ => exportProgress,
    };
  }

  Duration _estimateWebExportTotal({required bool streaming}) {
    final secs = math.max(1, duration.inSeconds);
    if (streaming) {
      // Realtime capture + on-the-fly encode.
      return Duration(seconds: (secs * 1.08 + 16).round());
    }
    // Offline render + MP3 encode (usually much faster than realtime).
    return Duration(seconds: (secs * 0.26 + 12).round());
  }

  Duration _estimateNativeExportTotal() {
    final secs = math.max(1, duration.inSeconds);
    return Duration(seconds: (secs * 0.18 + 10).round());
  }

  String _fmtDuration(Duration d) {
    final s = d.inSeconds.clamp(0, 99 * 3600);
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  Future<void> exportAndShare({String format = 'mp3'}) async {
    if (!hasFile) {
      statusMessage = 'سەرەتا فایلێکی دەنگ یان ڤیدیۆ هەڵبژێرە.';
      notifyListeners();
      return;
    }

    format = format.toLowerCase() == 'wav' ? 'wav' : 'mp3';
    final formatLabel = format.toUpperCase();
    final mime = format == 'wav' ? 'audio/wav' : 'audio/mpeg';

    final webStreamingNow =
        usesWebEngine && (isStreamingFile || _web.isStreaming);
    _startExportTracking(
      hintTotal: usesWebEngine
          ? _estimateWebExportTotal(streaming: webStreamingNow)
          : _estimateNativeExportTotal(),
    );
    isBusy = true;
    statusMessage = 'پرۆسێس و خەزنکردنی $formatLabel...';
    notifyListeners();

    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final outName = 'dengsazi_$stamp.$format';

      // ---- Web: OfflineAudio render + encode + browser download ----
      if (usesWebEngine) {
        _updateExportTracking(stage: 'start', progress: 0.01);
        statusMessage = 'خەزنکردنی خێرا ($formatLabel)...';
        notifyListeners();
        final progressTimer = Timer.periodic(
          const Duration(milliseconds: 400),
          (_) {
            final p = _web.exportProgress;
            if (p.stage.isEmpty) return;
            final overall = _overallProgressFromWebStage(p.stage, p.progress);
            _updateExportTracking(stage: p.stage, progress: overall);
            final pct = (overall * 100).clamp(0, 100).round();
            final rem = exportRemaining;
            final eta = rem == null ? '' : ' | ماوە: ${_fmtDuration(rem)}';
            statusMessage = switch (p.stage) {
              'record' => 'تۆمارکردنی دەنگ... $pct%$eta',
              'encode' => 'دروستکردنی $formatLabel... $pct%$eta',
              'decode' => 'کردنەوەی دەنگ...$eta',
              'render' => 'پرۆسێسی ئێفێکت... $pct%$eta',
              'save' => 'خەزنکردن... $pct%',
              _ => 'پرۆسێسکردن... $pct%$eta',
            };
            notifyListeners();
          },
        );
        try {
          final savedName = await _web.downloadExport(outName, effects);
          _updateExportTracking(stage: 'save', progress: 1.0);
          lastExportPath = savedName;
          statusMessage = 'خەزنکرا ($formatLabel): $savedName';
        } finally {
          progressTimer.cancel();
        }
        return;
      }

      await pause();
      _updateExportTracking(stage: 'native', progress: 0.12);

      // ---- Native / Desktop ----
      Uint8List? outBytes;
      String? outPath;

      if (_processor.isSupported) {
        statusMessage = 'پرۆسێسی خێرا → $formatLabel...';
        notifyListeners();
        _updateExportTracking(stage: 'native', progress: 0.28);

        var inputPath = filePath;
        if (inputPath == null || inputPath.startsWith('memory:')) {
          if (fileBytes == null || fileBytes!.isEmpty) {
            throw Exception('ناوەڕۆکی فایل بۆ پرۆسێس بەردەست نییە.');
          }
          final ext = p.extension(fileName ?? 'audio.wav');
          inputPath = await native_file.writeTempBytes(
            fileBytes!,
            'dengsazi_src_$stamp${ext.isEmpty ? '.wav' : ext}',
          );
        }

        final result = await _processor.render(
          inputPath: inputPath,
          effects: effects,
          format: format,
        );
        if (!result.success || result.outputPath == null) {
          throw Exception(result.error ?? 'پرۆسێسی دەنگ سەرکەوتوو نەبوو.');
        }
        outPath = result.outputPath;
        outBytes = await native_file.readFileBytes(result.outputPath!);
        _updateExportTracking(stage: 'native', progress: 0.85);
      } else if (fileBytes != null && fileBytes!.isNotEmpty) {
        outBytes = fileBytes;
        statusMessage = 'FFmpeg بەردەست نییە — فایلی سەرەکی خەزن دەکرێت.';
        notifyListeners();
        _updateExportTracking(stage: 'native', progress: 0.75);
      } else {
        throw Exception('ناتوانرێت دەنگ لەم پلاتفۆرمە خەزن بکرێت.');
      }

      _updateExportTracking(stage: 'save', progress: 0.92);
      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'خەزنکردنی دەنگ وەک $formatLabel',
        fileName: outName,
        type: FileType.custom,
        allowedExtensions: [format],
        bytes: outBytes,
      );

      if (savedPath != null && savedPath.isNotEmpty) {
        if (outBytes != null && native_file.canUseNativeFiles) {
          // Desktop often returns path only — write the processed audio there.
          await native_file.writeAbsolutePath(savedPath, outBytes);
        }
        lastExportPath = savedPath;
        _updateExportTracking(stage: 'save', progress: 1.0);
        statusMessage = 'خەزنکرا ($formatLabel): $savedPath';
      } else if (outPath != null) {
        // Cancelled / unsupported dialog → share processed file.
        lastExportPath = outPath;
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(outPath, mimeType: mime)],
            text: 'دەنگسازی پڕۆ — $formatLabel',
          ),
        );
        _updateExportTracking(stage: 'save', progress: 1.0);
        statusMessage = 'ئامادەیە بۆ شەیر/خەزن ($formatLabel): $outPath';
      } else if (outBytes != null && native_file.canUseNativeFiles) {
        final docsPath = await native_file.writeDocumentsFile(
          outBytes,
          p.join('dengsazi_exports', outName),
        );
        lastExportPath = docsPath;
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(docsPath, mimeType: mime)],
            text: 'دەنگسازی پڕۆ — $formatLabel',
          ),
        );
        _updateExportTracking(stage: 'save', progress: 1.0);
        statusMessage = 'خەزنکرا ($formatLabel): $docsPath';
      } else {
        statusMessage = 'خەزنکردن هەڵوەشایەوە.';
      }
    } catch (e) {
      statusMessage = 'هەڵەی خەزنکردن: $e';
    } finally {
      isBusy = false;
      _stopExportTracking();
      notifyListeners();
    }
  }

  /// Upsample/downsample peaks to a capped envelope for VU (safe for long audio).
  List<double> _buildMeterPeaks(List<double> src, Duration dur) {
    if (src.isEmpty) return const [];
    final secs = math.max(0.5, dur.inMilliseconds / 1000.0);
    final targetHz = secs > 600
        ? 4.0
        : secs > 180
        ? 8.0
        : 20.0;
    final count = math
        .max(src.length, (secs * targetHz).round())
        .clamp(2, 3600);
    final out = List<double>.filled(count, 0);
    for (var i = 0; i < count; i++) {
      final t = i / (count - 1);
      final exact = t * (src.length - 1);
      final i0 = exact.floor().clamp(0, src.length - 1);
      final i1 = math.min(src.length - 1, i0 + 1);
      final frac = exact - i0;
      final v = src[i0] * (1 - frac) + src[i1] * frac;
      out[i] = v <= 0.05 ? 0.0 : ((v - 0.05) / 0.95).clamp(0.0, 1.0);
    }
    return out;
  }

  String _mimeForName(String name) {
    final ext = name.split('.').last.toLowerCase();
    return switch (ext) {
      'wav' => 'audio/wav',
      'mp3' => 'audio/mpeg',
      'm4a' || 'mp4' || 'm4v' => 'audio/mp4',
      'aac' => 'audio/aac',
      'ogg' || 'webm' => 'audio/ogg',
      'flac' => 'audio/flac',
      'wma' => 'audio/x-ms-wma',
      'mov' => 'audio/mp4',
      _ => 'audio/mpeg',
    };
  }

  bool _isVideoFileName(String name) {
    final ext = name.split('.').last.toLowerCase();
    const video = {
      'mp4',
      'mov',
      'webm',
      'mkv',
      'avi',
      'm4v',
      '3gp',
      'mpeg',
      'mpg',
    };
    return video.contains(ext);
  }

  List<double> _peaksFromBytes(Uint8List bytes, {int bars = 8000}) {
    if (bytes.isEmpty) return List.filled(64, 0.0);
    final start = bytes.length > 8192 ? 4096 : 0;
    final usable = bytes.length - start;
    final step = usable > 2 * 1024 * 1024 ? 8 : 2;
    final n = math.min(bars, math.max(400, usable ~/ 32));
    final chunk = math.max(step, usable ~/ n);
    final peaks = List<double>.filled(n, 0.0);
    var peakOfPeaks = 0.0;
    for (var i = 0; i < n; i++) {
      final from = start + i * chunk;
      final to = math.min(bytes.length, from + chunk);
      if (from >= bytes.length) continue;
      var maxA = 0.0;
      for (var j = from; j + 1 < to; j += step) {
        double a;
        if ((j - start).isEven && j + 1 < to) {
          final lo = bytes[j];
          final hi = bytes[j + 1];
          var signed = lo | (hi << 8);
          if (signed >= 0x8000) signed -= 0x10000;
          a = signed.abs() / 32768.0;
        } else {
          a = (bytes[j] - 128).abs() / 128.0;
        }
        if (a > maxA) maxA = a;
      }
      final v = maxA < 0.006 ? 0.0 : math.min(1.0, maxA);
      peaks[i] = v;
      if (v > peakOfPeaks) peakOfPeaks = v;
    }
    if (peakOfPeaks > 0.02) {
      final gain = 0.97 / peakOfPeaks;
      for (var i = 0; i < peaks.length; i++) {
        peaks[i] = math.min(1.0, peaks[i] * gain);
      }
    }
    return peaks;
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _projectSaveDebounce?.cancel();
    _peakDebounce?.cancel();
    _exportUiTicker?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _playSub?.cancel();
    _player.dispose();
    _web.dispose();
    super.dispose();
  }
}
