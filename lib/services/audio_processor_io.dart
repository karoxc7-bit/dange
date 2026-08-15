import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/effect_settings.dart';
import '../models/noise_smart.dart';
import '../models/process_result.dart';
import 'pcm_peak_scan.dart';

bool get isFfmpegSupported => true;

int? _peakSessionId;

/// Stop an in-flight waveform decode so playback isn't fighting FFmpeg.
Future<void> cancelPeakExtraction() async {
  final id = _peakSessionId;
  _peakSessionId = null;
  if (id == null) return;
  try {
    await FFmpegKit.cancel(id);
  } catch (_) {}
}

/// Extract waveform peaks without loading the whole PCM as a Dart List.
/// Uses downsampled mono PCM and streaming max-per-bin — safe for long files.
Future<List<double>> extractWaveformPeaks(
  String inputPath, {
  int bars = 24000,
}) async {
  final dir = await getTemporaryDirectory();
  final pcmPath =
      p.join(dir.path, 'peaks_${DateTime.now().millisecondsSinceEpoch}.raw')
          .replaceAll('\\', '/');
  final input = _escape(inputPath).replaceAll('\\', '/');

  List<double> flatFallback() => List<double>.filled(bars.clamp(40, 400), 0.0);

  // 12 kHz mono PCM → fine waveform without loading full audio.
  final cmd =
      '-y -threads 0 -i "$input" -vn -ac 1 -ar 12000 -f s16le -acodec pcm_s16le "$pcmPath"';

  final done = Completer<FFmpegSession>();
  final session = await FFmpegKit.executeAsync(cmd, (s) {
    if (!done.isCompleted) done.complete(s);
  });
  _peakSessionId = session.getSessionId();

  FFmpegSession finished;
  try {
    finished = await done.future.timeout(const Duration(seconds: 40));
  } catch (_) {
    try {
      final id = session.getSessionId();
      if (id != null) await FFmpegKit.cancel(id);
    } catch (_) {}
    try {
      finished = await FFmpegKit.execute(cmd);
    } catch (_) {
      return flatFallback();
    }
  } finally {
    if (_peakSessionId == session.getSessionId()) {
      _peakSessionId = null;
    }
  }

  final code = await finished.getReturnCode();
  if (!ReturnCode.isSuccess(code)) {
    await File(pcmPath).delete().catchError((_) => File(pcmPath));
    return flatFallback();
  }

  final file = File(pcmPath);
  if (!await file.exists()) return flatFallback();

  final length = await file.length();
  if (length < 4) {
    await file.delete().catchError((_) => file);
    return flatFallback();
  }

  final sampleCount = length ~/ 2;
  // ~2.7 ms bins at 12 kHz — enough for speech peaks and quiet valleys.
  final ideal = math.max(400, sampleCount ~/ 32);
  final cappedBars = math.min(bars, math.min(ideal, 28000));

  try {
    try {
      return await scanPcmPeaksInIsolate(pcmPath, cappedBars, sampleCount);
    } catch (_) {
      return scanPcmPeaksSync(pcmPath, cappedBars, sampleCount);
    }
  } catch (_) {
    return flatFallback();
  } finally {
    await file.delete().catchError((_) => file);
  }
}

/// Pull audio-only from a video (or any media) container. Never keeps video.
Future<ProcessResult> extractAudioOnly(String inputPath) async {
  final dir = await getTemporaryDirectory();
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final outM4a = p.join(dir.path, 'dengsazi_audio_$stamp.m4a');
  final outWav = p.join(dir.path, 'dengsazi_audio_$stamp.wav');

  // Prefer AAC — smaller & fast. -vn drops all video streams.
  // Soft denoise is applied at export; keep extract cheap.
  final attempts = <(String path, String cmd)>[
    (
      outM4a,
      '-y -i "${_escape(inputPath)}" -vn -map 0:a:0 -c:a aac -b:a 192k "${_escape(outM4a)}"',
    ),
    (
      outWav,
      '-y -i "${_escape(inputPath)}" -vn -map 0:a:0 -ac 2 -ar 44100 -c:a pcm_s16le "${_escape(outWav)}"',
    ),
  ];

  for (final (outPath, cmd) in attempts) {
    final session = await FFmpegKit.execute(cmd);
    final code = await session.getReturnCode();
    if (!ReturnCode.isSuccess(code)) continue;
    final file = File(outPath);
    if (await file.exists() && await file.length() > 0) {
      return ProcessResult(success: true, outputPath: outPath);
    }
  }

  return const ProcessResult(
    success: false,
    error: 'نەتوانرا دەنگ لە ڤیدیۆ دەربهێنرێت.',
  );
}

Future<ProcessResult> render({
  required String inputPath,
  required ProjectEffects effects,
  String format = 'wav',
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final outDir = Directory(p.join(dir.path, 'dengsazi_exports'));
  if (!await outDir.exists()) {
    await outDir.create(recursive: true);
  }

  final stamp = DateTime.now().millisecondsSinceEpoch;
  final outputPath = p.join(outDir.path, 'dengsazi_$stamp.$format');
  final filter = buildFilterGraph(effects);

  final codecArgs = format == 'mp3'
      ? '-c:a libmp3lame -q:a 4 -ar 44100 -ac 2'
      : '-c:a pcm_s16le -ar 44100 -ac 2';

  // Fast path: threads=0, lighter filters, VBR q=4 (~160kbps).
  final cmd =
      '-y -threads 0 -i "${_escape(inputPath)}" -vn -af "$filter" $codecArgs "${_escape(outputPath)}"';

  final session = await FFmpegKit.execute(cmd);
  final code = await session.getReturnCode();

  if (ReturnCode.isSuccess(code)) {
    return ProcessResult(success: true, outputPath: outputPath);
  }

  final logs = await session.getAllLogsAsString();
  return ProcessResult(
    success: false,
    error: logs?.trim().isNotEmpty == true
        ? logs
        : 'پرۆسێسی دەنگ سەرکەوتوو نەبوو.',
  );
}

String buildFilterGraph(ProjectEffects e) {
  final filters = <String>[];

  filters.add('highpass=f=70');

  if (e.noise.enabled) {
    filters.add(NoiseSmart.from(e.noise).ffmpegChain());
  }

  if (e.bass.enabled) {
    final drive = e.bass.gainDb.clamp(-18.0, 18.0);
    final bass = (e.bass.knobs['bass'] ?? 0.6);
    final bassFreq = 60 + (e.bass.knobs['bassFreq'] ?? 0.35) * 140;
    final lowMid = (e.bass.knobs['lowMid'] ?? 0.5);
    final g1 = (-8 + bass * 18 + drive * 0.9).clamp(-18.0, 18.0);
    final g2 = (-6 + lowMid * 12 + drive * 0.35).clamp(-12.0, 12.0);
    filters.add(
      'bass=g=${g1.toStringAsFixed(1)}:f=${bassFreq.toStringAsFixed(0)},'
      'equalizer=f=320:width_type=q:width=0.9:g=${g2.toStringAsFixed(1)}',
    );
  }

  if (e.treble.enabled) {
    final drive = e.treble.gainDb.clamp(-18.0, 18.0);
    final highMid = e.treble.knobs['highMid'] ?? 0.5;
    final brill = e.treble.knobs['brilliance'] ?? 0.45;
    final g1 = (-5 + highMid * 13 + drive * 0.45).clamp(-14.0, 14.0);
    final g2 = (-6 + brill * 13 + drive * 0.85).clamp(-16.0, 16.0);
    filters.add(
      'equalizer=f=3200:width_type=q:width=0.85:g=${g1.toStringAsFixed(1)},'
      'treble=g=${g2.toStringAsFixed(1)}:f=10500',
    );
  }

  if (e.echo.enabled) {
    final feedback = e.echo.knobs['feedback'] ?? 0.55;
    final time = e.echo.knobs['time'] ?? 0.55;
    final level = e.echo.knobs['level'] ?? 0.65;
    final send = _dbToLinear(e.echo.gainDb).clamp(0.1, 2.5);
    final delayMs = (180 + time * 520).round();
    final decay = (0.15 + feedback * 0.55).clamp(0.05, 0.75);
    final wet = (0.08 + level * 0.35 * send).clamp(0.05, 0.7);
    filters.add(
      'aecho=0.8:${wet.toStringAsFixed(2)}:$delayMs:${decay.toStringAsFixed(2)}',
    );
  }

  if (e.reverb.enabled) {
    final size = e.reverb.knobs['size'] ?? 0.4;
    final mix = e.reverb.knobs['mix'] ?? 0.25;
    final decay = e.reverb.knobs['decay'] ?? 0.45;
    final send = _dbToLinear(e.reverb.gainDb).clamp(0.1, 2.5);
    final roomScale = (0.85 + size * 1.85).clamp(0.85, 2.7);
    final baseDelays = <int>[17, 26, 39, 55, 74, 97];
    final delays = baseDelays
        .map((d) => (d * roomScale).round().clamp(12, 360))
        .toList();
    final tail = (0.26 + decay * 0.66).clamp(0.14, 0.92);
    final decays = <double>[
      tail,
      (tail * 0.88).clamp(0.08, 0.85),
      (tail * 0.76).clamp(0.06, 0.8),
      (tail * 0.65).clamp(0.05, 0.74),
      (tail * 0.54).clamp(0.04, 0.68),
      (tail * 0.44).clamp(0.03, 0.6),
    ];
    final wet = (0.1 + mix * 0.85 * send).clamp(0.04, 1.35);
    final wet2 = (wet * 0.46).clamp(0.02, 0.62);
    final hp = (90 + size * 120).round();
    final lp =
        (8300 - (decay * 0.6 + size * 0.4) * 5200).round().clamp(2200, 9000);
    final diffuseA = (delays[3] + 41).clamp(40, 520);
    final diffuseB = (delays[5] + 77).clamp(55, 620);
    final diffuseDecayA = (tail * 0.55).clamp(0.06, 0.58);
    final diffuseDecayB = (tail * 0.43).clamp(0.05, 0.5);
    filters.add(
      'aecho=0.78:${wet.toStringAsFixed(2)}:${delays.join('|')}:${decays.map((v) => v.toStringAsFixed(2)).join('|')},'
      'highpass=f=$hp,lowpass=f=$lp,'
      'aecho=1.0:${wet2.toStringAsFixed(2)}:$diffuseA|$diffuseB:${diffuseDecayA.toStringAsFixed(2)}|${diffuseDecayB.toStringAsFixed(2)}',
    );
  }

  final comp = e.master.compression.clamp(0.0, 1.0);
  if (comp > 0.02) {
    final thr = (-18 - comp * 14).toStringAsFixed(1);
    final ratio = (1.5 + comp * 4).toStringAsFixed(1);
    filters.add('acompressor=threshold=${thr}dB:ratio=$ratio:attack=20:release=220');
  }

  final vol = e.master.volume.clamp(0.0, 1.5);
  if ((vol - 1.0).abs() > 0.01) {
    filters.add('volume=${vol.toStringAsFixed(3)}');
  }

  final pan = e.master.pan.clamp(-1.0, 1.0);
  if (pan.abs() > 0.02) {
    filters.add('stereotools=mlev=1:slev=1:sbal=${pan.toStringAsFixed(2)}');
  }

  filters.add('alimiter=limit=0.95');
  return filters.join(',');
}

double _dbToLinear(double db) => math.pow(10, db / 20).toDouble();

String _escape(String path) => path.replaceAll('"', '\\"');
