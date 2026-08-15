import '../models/effect_settings.dart';
import '../models/process_result.dart';
import 'audio_processor_stub.dart'
    if (dart.library.io) 'audio_processor_io.dart' as impl;

export '../models/process_result.dart';

/// Cross-platform facade. Mobile uses FFmpeg; web is preview-only.
class AudioProcessor {
  bool get isSupported => impl.isFfmpegSupported;

  Future<List<double>> extractWaveformPeaks(
    String inputPath, {
    int bars = 24000,
  }) =>
      impl.extractWaveformPeaks(inputPath, bars: bars);

  Future<void> cancelPeakExtraction() => impl.cancelPeakExtraction();

  /// Extract audio track only from video/media (native FFmpeg).
  Future<ProcessResult> extractAudioOnly(String inputPath) =>
      impl.extractAudioOnly(inputPath);

  Future<ProcessResult> render({
    required String inputPath,
    required ProjectEffects effects,
    String format = 'wav',
  }) =>
      impl.render(inputPath: inputPath, effects: effects, format: format);

  String buildFilterGraph(ProjectEffects effects) =>
      impl.buildFilterGraph(effects);
}
