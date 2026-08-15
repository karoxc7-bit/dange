import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

/// Isolate entry lives in this plugin-free library so FFmpeg MethodChannels
/// are not initialized on the background isolate.
Future<List<double>> scanPcmPeaksInIsolate(
  String pcmPath,
  int cappedBars,
  int sampleCount,
) {
  return Isolate.run(
    () => scanPcmPeaksSync(pcmPath, cappedBars, sampleCount),
  );
}

List<double> scanPcmPeaksSync(
  String pcmPath,
  int cappedBars,
  int sampleCount,
) {
  final chunkSamples = math.max(1, sampleCount ~/ cappedBars);
  final peaks = List<double>.filled(cappedBars, 0.0);
  final raf = File(pcmPath).openSync();
  try {
    const blockBytes = 64 * 1024;
    var sampleIndex = 0;
    var bin = 0;
    var binMax = 0.0;
    var inBin = 0;
    while (sampleIndex < sampleCount && bin < cappedBars) {
      final remainingBytes = (sampleCount - sampleIndex) * 2;
      final toRead = math.min(blockBytes, remainingBytes);
      if (toRead <= 0) break;
      final bytes = raf.readSync(toRead);
      final bd = ByteData.sublistView(bytes);
      for (var i = 0; i + 1 < bytes.length; i += 2) {
        final signed = bd.getInt16(i, Endian.little);
        final a = signed.abs() / 32768.0;
        if (a > binMax) binMax = a;
        inBin++;
        sampleIndex++;
        if (inBin >= chunkSamples) {
          peaks[bin] = binMax < 0.006 ? 0.0 : math.min(1.0, binMax);
          bin++;
          binMax = 0;
          inBin = 0;
          if (bin >= cappedBars) break;
        }
      }
    }
    if (bin < cappedBars && inBin > 0) {
      peaks[bin] = binMax < 0.006 ? 0.0 : math.min(1.0, binMax);
    }
  } finally {
    raf.closeSync();
  }

  var peakOfPeaks = 0.0;
  for (final v in peaks) {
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
