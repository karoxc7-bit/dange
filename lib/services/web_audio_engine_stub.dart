import 'dart:async';
import 'dart:typed_data';

import '../models/effect_settings.dart';

/// Stub for non-web platforms.
class WebAudioEngine {
  bool get isAvailable => false;

  Stream<Duration> get positionStream => const Stream.empty();
  Stream<bool> get playingStream => const Stream.empty();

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
    throw UnsupportedError('WebAudioEngine only on web');
  }

  Future<({Duration duration, List<double> peaks, List<double> envelope})>
      loadBytes(
    Uint8List bytes,
  ) async {
    throw UnsupportedError('WebAudioEngine only on web');
  }

  bool get isStreaming => false;

  bool get isGraphBypassed => false;

  Map<String, double>? noiseAnalysis() => null;

  ({String stage, double progress}) get exportProgress =>
      (stage: '', progress: 0.0);

  void applyEffects(ProjectEffects e) {}

  void applyLiveEffects(ProjectEffects e) {}

  Future<String> downloadExport(String filename, ProjectEffects effects) async {
    throw UnsupportedError('Web export only');
  }

  Future<Uint8List> exportWavBytes(ProjectEffects effects) async {
    throw UnsupportedError('Web export only');
  }

  Future<void> play() async {}
  void pause() {}
  void stop() {}
  void setLoop(bool on) {}
  bool get isLooping => false;
  void setFxBypass(bool on) {}
  bool get isFxBypassed => false;
  void seek(Duration position) {}

  Duration get position => Duration.zero;
  Duration get duration => Duration.zero;
  bool get isPlaying => false;

  ({double left, double right}) getLevels() => (left: 0.0, right: 0.0);

  void dispose() {}
}
