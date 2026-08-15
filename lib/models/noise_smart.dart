import 'effect_settings.dart';

/// Three user knobs + a 0…−60 dB fader drive a hardware-style NR chain.
///
/// Fader = noise floor / threshold (0 = gentle, −60 = deep).
/// Reduction = how hard spectral subtraction works.
/// Voice protect = restores the speech band after NR so the original timbre
/// stays. Hiss = mains hum + air hiss.
class NoiseSmart {
  NoiseSmart._({
    required this.reduction,
    required this.voiceProtect,
    required this.hiss,
    required this.thresholdDb,
    required this.depth,
  });

  final double reduction;
  final double voiceProtect;
  final double hiss;

  /// 0 (top) … −60 (bottom). Deeper = more of the signal is treated as noise.
  final double thresholdDb;

  /// 0 at 0 dB, 1 at −60 dB.
  final double depth;

  /// Legacy makeup-gain sessions used +1…+4 dB. Zero is a valid fader top.
  static double thresholdDbFrom(EffectModuleSettings m) {
    final g = m.gainDb;
    if (g > 0) return -34;
    return g.clamp(-60.0, 0.0);
  }

  factory NoiseSmart.from(EffectModuleSettings m) {
    final k = m.knobs;
    final reduction = (k['reduction'] ?? 0.78).clamp(0.0, 1.0);
    final protect = (k['voiceProtect'] ?? 0.82).clamp(0.0, 1.0);
    final hiss = (k['hiss'] ?? 0.5).clamp(0.0, 1.0);
    final thresholdDb = thresholdDbFrom(m);
    final depth = (-thresholdDb / 60.0).clamp(0.0, 1.0);
    return NoiseSmart._(
      reduction: reduction,
      voiceProtect: protect,
      hiss: hiss,
      thresholdDb: thresholdDb,
      depth: depth,
    );
  }

  Map<String, Object?> toWebMap({
    required bool enabled,
    required double gainDb,
  }) =>
      {
        'enabled': enabled,
        'reduction': reduction,
        'threshold': (0.28 + depth * 0.55).clamp(0.2, 0.92),
        'sensitivity': (0.42 + reduction * 0.28 + depth * 0.18).clamp(0.35, 0.9),
        'voiceProtect': voiceProtect,
        'wind': (0.22 + depth * 0.45 * (1 - voiceProtect * 0.2)).clamp(0.15, 0.75),
        'hiss': hiss,
        'artifact': (0.62 + reduction * 0.2 + voiceProtect * 0.12).clamp(0.55, 0.95),
        'aiSmart': true,
        'gainDb': thresholdDb,
        'thresholdDb': thresholdDb,
      };

  /// Aggressive spectral NR, then a speech-band restore so the voice stays.
  String ffmpegChain() {
    final chain = <String>[];

    final windHp = (70 + depth * 28 * (1 - voiceProtect * 0.35)).round().clamp(55, 110);
    chain.add('highpass=f=$windHp:poles=2');

    if (hiss > 0.08) {
      final depthHum = (-12 - hiss * 16 - depth * 4).clamp(-28.0, -8.0);
      final g = depthHum.toStringAsFixed(1);
      for (final f in [50, 100, 60, 120]) {
        chain.add('equalizer=f=$f:width_type=q:width=32:g=$g');
      }
    }

    // Professional NR amount: fader depth + Reduction knob. Voice protect
    // only shaves a little so consonants aren't sanded off.
    final nr = (14 +
            reduction * 22 +
            depth * 16 -
            voiceProtect * 4)
        .clamp(10.0, 38.0)
        .toStringAsFixed(1);
    final nf = thresholdDb.clamp(-80.0, -20.0).toStringAsFixed(1);
    chain.add('afftdn=nr=$nr:nf=$nf:nt=w:tr=1');

    // Restore original voice body / presence after subtraction.
    if (voiceProtect > 0.05) {
      final chest = (voiceProtect * 1.8).toStringAsFixed(1);
      final presence = (voiceProtect * 2.4).toStringAsFixed(1);
      final air = (voiceProtect * 1.1 * (1 - hiss * 0.35)).toStringAsFixed(1);
      chain.add('equalizer=f=280:width_type=q:width=0.75:g=$chest');
      chain.add('equalizer=f=1650:width_type=q:width=0.85:g=$presence');
      chain.add('equalizer=f=3400:width_type=q:width=1.05:g=$air');
    }

    final hissCut =
        (-(0.4 + depth) * hiss * 7 * (1 - voiceProtect * 0.45)).clamp(-8.0, 0.0);
    if (hissCut < -0.2) {
      chain.add(
        'treble=g=${hissCut.toStringAsFixed(1)}:f=${(7000 + voiceProtect * 2200).round()}',
      );
    }

    final lp = (17500 - depth * 2500 * (1 - voiceProtect * 0.7))
        .round()
        .clamp(13000, 18000);
    chain.add('lowpass=f=$lp');

    return chain.join(',');
  }
}
