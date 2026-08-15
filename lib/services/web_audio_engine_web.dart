import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

import '../models/effect_settings.dart';
import '../models/noise_smart.dart';

/// Bridge to window.DengsaziEngine (web/quran_audio_engine.js).
class WebAudioEngine {
  WebAudioEngine();

  Timer? _posTimer;
  final _positionController = StreamController<Duration>.broadcast();
  final _playingController = StreamController<bool>.broadcast();

  Stream<Duration> get positionStream => _positionController.stream;
  Stream<bool> get playingStream => _playingController.stream;

  bool get isAvailable {
    if (!kIsWeb) return false;
    return globalContext.has('DengsaziEngine');
  }

  JSObject get _engine {
    final eng = globalContext['DengsaziEngine'];
    if (eng == null) {
      throw StateError('DengsaziEngine JS not loaded');
    }
    return eng as JSObject;
  }

  Map<String, Object?> _settingsMap(ProjectEffects e) => {
        'noise': NoiseSmart.from(e.noise).toWebMap(
          enabled: e.noise.enabled,
          gainDb: e.noise.gainDb,
        ),
        'reverb': {
          'enabled': e.reverb.enabled,
          'size': e.reverb.knobs['size'] ?? 0.4,
          'mix': e.reverb.knobs['mix'] ?? 0.25,
          'decay': e.reverb.knobs['decay'] ?? 0.45,
          'gainDb': e.reverb.gainDb,
        },
        'echo': {
          'enabled': e.echo.enabled,
          'feedback': e.echo.knobs['feedback'] ?? 0.55,
          'time': e.echo.knobs['time'] ?? 0.55,
          'level': e.echo.knobs['level'] ?? 0.65,
          'gainDb': e.echo.gainDb,
        },
        'bass': {
          'enabled': e.bass.enabled,
          'bass': e.bass.knobs['bass'] ?? 0.5,
          'bassFreq': e.bass.knobs['bassFreq'] ?? 0.35,
          'lowMid': e.bass.knobs['lowMid'] ?? 0.5,
          'gainDb': e.bass.gainDb,
        },
        'treble': {
          'enabled': e.treble.enabled,
          'highMid': e.treble.knobs['highMid'] ?? 0.5,
          'brilliance': e.treble.knobs['brilliance'] ?? 0.45,
          'gainDb': e.treble.gainDb,
        },
        'master': {
          'volume': e.master.volume,
          'pan': e.master.pan,
          'compression': e.master.compression,
        },
      };

  Future<
      ({
        Duration duration,
        List<double> peaks,
        List<double> envelope,
        String name,
        bool streaming,
        int size,
        bool fromVideo,
      })> pickAndLoad() async {
    final promise = _engine.callMethod('pickAndLoad'.toJS) as JSPromise;
    final result = await promise.toDart as JSObject;
    return _parseLoadResult(result);
  }

  Future<({Duration duration, List<double> peaks, List<double> envelope})>
      loadBytes(
    Uint8List bytes,
  ) async {
    // Hard guard — never push huge blobs through Dart↔JS (OOM).
    if (bytes.lengthInBytes >= 28 * 1024 * 1024) {
      throw StateError(
        'فایل زۆر گەورەیە. لە وێبدا «هێنانی فایل» بەکاربهێنە بۆ streaming.',
      );
    }
    final jsBytes = bytes.toJS;
    final promise = _engine.callMethod('loadBytes'.toJS, jsBytes) as JSPromise;
    final result = await promise.toDart as JSObject;
    final parsed = _parseLoadResult(result);
    return (
      duration: parsed.duration,
      peaks: parsed.peaks,
      envelope: parsed.envelope,
    );
  }

  ({
    Duration duration,
    List<double> peaks,
    List<double> envelope,
    String name,
    bool streaming,
    int size,
    bool fromVideo,
  }) _parseLoadResult(JSObject result) {
    final durationSec =
        (result.getProperty('duration'.toJS) as JSNumber).toDartDouble;
    final peaksJs = result.getProperty('peaks'.toJS) as JSArray;
    final peaks = <double>[];
    final peaksLen = peaksJs.length;
    for (var i = 0; i < peaksLen; i++) {
      peaks.add((peaksJs.getProperty(i.toJS) as JSNumber).toDartDouble);
    }

    final envelope = <double>[];
    final envJs = result.getProperty('envelope'.toJS);
    if (envJs != null) {
      final arr = envJs as JSArray;
      final envLen = arr.length;
      for (var i = 0; i < envLen; i++) {
        envelope.add((arr.getProperty(i.toJS) as JSNumber).toDartDouble);
      }
    }

    final name =
        (result.getProperty('name'.toJS) as JSString?)?.toDart ?? 'audio';
    final streaming =
        (result.getProperty('streaming'.toJS) as JSBoolean?)?.toDart ?? false;
    final size =
        ((result.getProperty('size'.toJS) as JSNumber?)?.toDartDouble ?? 0)
            .round();
    final fromVideo =
        (result.getProperty('fromVideo'.toJS) as JSBoolean?)?.toDart ??
            _looksLikeVideo(name);

    return (
      duration: Duration(milliseconds: (durationSec * 1000).round()),
      peaks: peaks,
      envelope: envelope,
      name: name,
      streaming: streaming,
      size: size,
      fromVideo: fromVideo,
    );
  }

  bool _looksLikeVideo(String name) {
    final ext = name.split('.').last.toLowerCase();
    return const {
      'mp4',
      'mov',
      'webm',
      'mkv',
      'avi',
      'm4v',
      '3gp',
      'mpeg',
      'mpg',
    }.contains(ext);
  }

  bool get isStreaming {
    try {
      return (_engine.callMethod('isStreaming'.toJS) as JSBoolean).toDart;
    } catch (_) {
      return false;
    }
  }

  /// iOS Safari sometimes returns a silent audio graph; playback then runs
  /// through a plain media element and live effects are inaudible.
  bool get isGraphBypassed {
    try {
      return (_engine.callMethod('isGraphBypassed'.toJS) as JSBoolean).toDart;
    } catch (_) {
      return false;
    }
  }

  /// AI Smart Mode readout: measured noise floor plus the values the engine
  /// actually chose. Null when the engine has no decoded buffer to look at.
  Map<String, double>? noiseAnalysis() {
    try {
      final res = _engine.callMethod('noiseAnalysis'.toJS);
      if (res == null) return null;
      final dart = res.dartify();
      if (dart is! Map) return null;
      return dart.map(
        (k, v) => MapEntry('$k', (v as num?)?.toDouble() ?? 0.0),
      );
    } catch (_) {
      return null;
    }
  }

  void applyEffects(ProjectEffects e) {
    _engine.callMethod('apply'.toJS, _settingsMap(e).jsify());
  }

  /// Apply FX instantly without starting offline denoise (used right after load).
  void applyLiveEffects(ProjectEffects e) {
    try {
      _engine.callMethod('applyLive'.toJS, _settingsMap(e).jsify());
    } catch (_) {
      applyEffects(e);
    }
  }

  /// Export progress reported by the JS engine.
  ({String stage, double progress}) get exportProgress {
    try {
      final r = _engine.callMethod('getExportProgress'.toJS) as JSObject;
      final stage = (r.getProperty('stage'.toJS) as JSString?)?.toDart ?? '';
      final progress =
          (r.getProperty('progress'.toJS) as JSNumber?)?.toDartDouble ?? 0;
      return (stage: stage, progress: progress);
    } catch (_) {
      return (stage: '', progress: 0.0);
    }
  }

  /// Download processed audio in the browser (picker first, then render).
  Future<String> downloadExport(String filename, ProjectEffects effects) async {
    // Apply FX first (single-arg callMethod is reliable on web).
    applyLiveEffects(effects);

    final promise =
        _engine.callMethod('downloadWav'.toJS, filename.toJS) as JSPromise;
    try {
      final result = await promise.toDart as JSObject;
      final name = (result.getProperty('name'.toJS) as JSString?)?.toDart;
      return name ?? filename;
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('خەزنکردن هەڵوەشایەوە') ||
          msg.contains('AbortError')) {
        rethrow;
      }
      throw StateError(
        'خەزنکردنی دەنگ سەرکەوتوو نەبوو (MP4/ڤیدیۆ). '
        'تەنها دەنگ دەخەزرێت — دووبارە هەوڵبدە یان فایلی بچووکتر بەکاربهێنە. '
        'وردەکاری: $e',
      );
    }
  }

  /// Get processed WAV bytes (for FilePicker.saveFile etc.).
  Future<Uint8List> exportWavBytes(ProjectEffects effects) async {
    applyEffects(effects);
    final promise = _engine.callMethod('exportWav'.toJS) as JSPromise;
    final jsBytes = await promise.toDart as JSUint8Array;
    return jsBytes.toDart;
  }

  Future<void> play() async {
    final promise = _engine.callMethod('play'.toJS) as JSPromise?;
    if (promise != null) await promise.toDart;
    _playingController.add(true);
    _startTicker();
  }

  void pause() {
    _engine.callMethod('pause'.toJS);
    _playingController.add(false);
    _stopTicker();
    _emitPosition();
  }

  void stop() {
    _engine.callMethod('stop'.toJS);
    _playingController.add(false);
    _stopTicker();
    _positionController.add(Duration.zero);
  }

  void setLoop(bool on) {
    try {
      _engine.callMethod('setLoop'.toJS, on.toJS);
    } catch (_) {}
  }

  bool get isLooping {
    try {
      return (_engine.callMethod('isLooping'.toJS) as JSBoolean).toDart;
    } catch (_) {
      return false;
    }
  }

  /// Hold-to-hear the untouched original (all FX off). Release restores.
  void setFxBypass(bool on) {
    try {
      _engine.callMethod('setFxBypass'.toJS, on.toJS);
    } catch (_) {}
  }

  bool get isFxBypassed {
    try {
      return (_engine.callMethod('isFxBypassed'.toJS) as JSBoolean).toDart;
    } catch (_) {
      return false;
    }
  }

  void seek(Duration position) {
    final sec = position.inMilliseconds / 1000.0;
    _engine.callMethod('seek'.toJS, sec.toJS);
    _emitPosition();
  }

  Duration get position {
    final sec =
        (_engine.callMethod('getPosition'.toJS) as JSNumber).toDartDouble;
    return Duration(milliseconds: (sec * 1000).round());
  }

  Duration get duration {
    final sec =
        (_engine.callMethod('getDuration'.toJS) as JSNumber).toDartDouble;
    return Duration(milliseconds: (sec * 1000).round());
  }

  bool get isPlaying {
    return (_engine.callMethod('isPlaying'.toJS) as JSBoolean).toDart;
  }

  /// Live stereo VU levels (0..1) while playing.
  ({double left, double right}) getLevels() {
    try {
      final result = _engine.callMethod('getLevels'.toJS) as JSObject;
      final l = (result.getProperty('l'.toJS) as JSNumber?)?.toDartDouble ?? 0;
      final r = (result.getProperty('r'.toJS) as JSNumber?)?.toDartDouble ?? 0;
      return (left: l.clamp(0.0, 1.0), right: r.clamp(0.0, 1.0));
    } catch (_) {
      return (left: 0.0, right: 0.0);
    }
  }

  void _startTicker() {
    _stopTicker();
    // Playhead UI ~30fps — VU meters tick independently at 60fps.
    _posTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!isPlaying) {
        _playingController.add(false);
        _stopTicker();
        return;
      }
      _emitPosition();
    });
  }

  void _stopTicker() {
    _posTimer?.cancel();
    _posTimer = null;
  }

  void _emitPosition() {
    _positionController.add(position);
  }

  void dispose() {
    _stopTicker();
    try {
      _engine.callMethod('dispose'.toJS);
    } catch (_) {}
    _positionController.close();
    _playingController.close();
  }
}
