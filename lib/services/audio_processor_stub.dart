import '../models/effect_settings.dart';
import '../models/process_result.dart';

bool get isFfmpegSupported => false;

Future<List<double>> extractWaveformPeaks(
  String inputPath, {
  int bars = 24000,
}) async {
  // No FFmpeg on this platform — flat stub (web uses WebAudioEngine peaks).
  return List<double>.filled(bars.clamp(40, 400), 0.0);
}

Future<void> cancelPeakExtraction() async {}

Future<ProcessResult> extractAudioOnly(String inputPath) async {
  return const ProcessResult(
    success: false,
    error:
        'دەرهێنانی دەنگ لە ڤیدیۆ لە وێب پێویستی بە FFmpeg نییە — وێب ڕاستەوخۆ دەنگ دەخوێنێتەوە.',
  );
}

Future<ProcessResult> render({
  required String inputPath,
  required ProjectEffects effects,
  String format = 'wav',
}) async {
  return const ProcessResult(
    success: false,
    error:
        'پرۆسێسی FFmpeg لە وێب پشتگیری ناکرێت — ئەپڵیکەیشنی موبایل بەکاربهێنە.',
  );
}

String buildFilterGraph(ProjectEffects e) {
  // Same mapping logic kept for UI/debug consistency on web.
  final filters = <String>[];
  if (e.noise.enabled) filters.add('afftdn');
  if (e.bass.enabled) filters.add('bass');
  if (e.treble.enabled) filters.add('treble');
  if (e.echo.enabled) filters.add('aecho');
  if (e.reverb.enabled) filters.add('reverb');
  filters.add('volume');
  return filters.join(',');
}
