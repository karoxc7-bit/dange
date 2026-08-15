import '../models/effect_settings.dart';

/// Studio presets tuned for Quran recitation, mosque spaces and nasheed.
class QuranPresets {
  /// Clean studio tilawah — natural voice, light room, strong voice protect.
  static ProjectEffects tilawahStudio() {
    return ProjectEffects(
      noise: EffectModuleSettings(
        enabled: true,
        gainDb: -34,
        knobs: {
          ...kNoiseDefaults,
          'reduction': 0.68,
          'threshold': 0.42,
          'sensitivity': 0.62,
          'voiceProtect': 0.86,
          'wind': 0.35,
          'hiss': 0.48,
          'artifact': 0.7,
        },
      ),
      reverb: EffectModuleSettings(
        enabled: true,
        gainDb: 0,
        knobs: {'size': 0.42, 'mix': 0.18, 'decay': 0.46},
      ),
      echo: EffectModuleSettings(
        enabled: false,
        gainDb: 0,
        knobs: {'feedback': 0.4, 'time': 0.45, 'level': 0.4},
      ),
      bass: EffectModuleSettings(
        enabled: true,
        gainDb: 2,
        knobs: {'lowMid': 0.52, 'bassFreq': 0.3, 'bass': 0.54},
      ),
      treble: EffectModuleSettings(
        enabled: true,
        gainDb: 2.5,
        knobs: {'highMid': 0.64, 'brilliance': 0.5},
      ),
      master: MasterSettings(volume: 1.0, pan: 0, compression: 0.4),
    );
  }

  /// Large mosque hall — wide space, long natural decay, warm body.
  static ProjectEffects mosqueHall() {
    return ProjectEffects(
      noise: EffectModuleSettings(
        enabled: true,
        gainDb: -34,
        knobs: {
          ...kNoiseDefaults,
          'reduction': 0.55,
          'threshold': 0.38,
          'sensitivity': 0.55,
          'voiceProtect': 0.9,
          'wind': 0.4,
          'hiss': 0.42,
          'artifact': 0.72,
        },
      ),
      reverb: EffectModuleSettings(
        enabled: true,
        gainDb: 1,
        knobs: {'size': 0.82, 'mix': 0.38, 'decay': 0.78},
      ),
      echo: EffectModuleSettings(
        enabled: true,
        gainDb: -6,
        knobs: {'feedback': 0.28, 'time': 0.62, 'level': 0.32},
      ),
      bass: EffectModuleSettings(
        enabled: true,
        gainDb: 3.5,
        knobs: {'lowMid': 0.58, 'bassFreq': 0.36, 'bass': 0.6},
      ),
      treble: EffectModuleSettings(
        enabled: true,
        gainDb: 1,
        knobs: {'highMid': 0.52, 'brilliance': 0.38},
      ),
      master: MasterSettings(volume: 1.0, pan: 0, compression: 0.34),
    );
  }

  /// Dome / grand space — deeper and longer than a typical hall.
  static ProjectEffects grandDome() {
    return ProjectEffects(
      noise: EffectModuleSettings(
        enabled: true,
        gainDb: -34,
        knobs: {
          ...kNoiseDefaults,
          'reduction': 0.5,
          'voiceProtect': 0.92,
          'artifact': 0.75,
          'hiss': 0.4,
        },
      ),
      reverb: EffectModuleSettings(
        enabled: true,
        gainDb: 2,
        knobs: {'size': 0.92, 'mix': 0.44, 'decay': 0.88},
      ),
      echo: EffectModuleSettings(
        enabled: true,
        gainDb: -4,
        knobs: {'feedback': 0.34, 'time': 0.7, 'level': 0.38},
      ),
      bass: EffectModuleSettings(
        enabled: true,
        gainDb: 4,
        knobs: {'lowMid': 0.6, 'bassFreq': 0.4, 'bass': 0.64},
      ),
      treble: EffectModuleSettings(
        enabled: true,
        gainDb: 0.5,
        knobs: {'highMid': 0.48, 'brilliance': 0.34},
      ),
      master: MasterSettings(volume: 0.98, pan: 0, compression: 0.3),
    );
  }

  /// Dry / clear — heavy denoise, almost no space. For noisy phone recordings.
  static ProjectEffects dryClear() {
    return ProjectEffects(
      noise: EffectModuleSettings(
        enabled: true,
        gainDb: -34,
        knobs: {
          ...kNoiseDefaults,
          'reduction': 0.88,
          'threshold': 0.55,
          'sensitivity': 0.72,
          'voiceProtect': 0.7,
          'wind': 0.55,
          'hiss': 0.68,
          'artifact': 0.78,
        },
      ),
      reverb: EffectModuleSettings(
        enabled: false,
        gainDb: 0,
        knobs: {'size': 0.28, 'mix': 0.08, 'decay': 0.28},
      ),
      echo: EffectModuleSettings(
        enabled: false,
        gainDb: 0,
        knobs: {'feedback': 0.4, 'time': 0.45, 'level': 0.4},
      ),
      bass: EffectModuleSettings(
        enabled: true,
        gainDb: 1,
        knobs: {'lowMid': 0.48, 'bassFreq': 0.28, 'bass': 0.46},
      ),
      treble: EffectModuleSettings(
        enabled: true,
        gainDb: 3.5,
        knobs: {'highMid': 0.7, 'brilliance': 0.58},
      ),
      master: MasterSettings(volume: 1.0, pan: 0, compression: 0.52),
    );
  }

  /// Close-mic intimate tilawah — soft presence, tiny room.
  static ProjectEffects intimateTilawah() {
    return ProjectEffects(
      noise: EffectModuleSettings(
        enabled: true,
        gainDb: -34,
        knobs: {
          ...kNoiseDefaults,
          'reduction': 0.74,
          'sensitivity': 0.66,
          'voiceProtect': 0.88,
          'wind': 0.5,
          'hiss': 0.55,
          'artifact': 0.68,
        },
      ),
      reverb: EffectModuleSettings(
        enabled: true,
        gainDb: -2,
        knobs: {'size': 0.28, 'mix': 0.12, 'decay': 0.32},
      ),
      echo: EffectModuleSettings(
        enabled: false,
        gainDb: 0,
        knobs: {'feedback': 0.35, 'time': 0.4, 'level': 0.35},
      ),
      bass: EffectModuleSettings(
        enabled: true,
        gainDb: 1.5,
        knobs: {'lowMid': 0.5, 'bassFreq': 0.28, 'bass': 0.5},
      ),
      treble: EffectModuleSettings(
        enabled: true,
        gainDb: 3,
        knobs: {'highMid': 0.68, 'brilliance': 0.55},
      ),
      master: MasterSettings(volume: 1.0, pan: 0, compression: 0.46),
    );
  }

  /// Balanced chain for Quran recitation.
  static ProjectEffects quranRecitation() => tilawahStudio();

  /// Warmer tone, gentle space and echo for nasheed / vocal chanting.
  static ProjectEffects nasheedChant() {
    return ProjectEffects(
      noise: EffectModuleSettings(
        enabled: true,
        gainDb: -34,
        knobs: {
          ...kNoiseDefaults,
          'reduction': 0.62,
          'sensitivity': 0.58,
          'voiceProtect': 0.84,
          'wind': 0.45,
          'artifact': 0.58,
        },
      ),
      reverb: EffectModuleSettings(
        enabled: true,
        gainDb: 0,
        knobs: {'size': 0.58, 'mix': 0.3, 'decay': 0.6},
      ),
      echo: EffectModuleSettings(
        enabled: true,
        gainDb: -2,
        knobs: {'feedback': 0.42, 'time': 0.5, 'level': 0.55},
      ),
      bass: EffectModuleSettings(
        enabled: true,
        gainDb: 4,
        knobs: {'lowMid': 0.58, 'bassFreq': 0.38, 'bass': 0.64},
      ),
      treble: EffectModuleSettings(
        enabled: true,
        gainDb: 1.5,
        knobs: {'highMid': 0.56, 'brilliance': 0.44},
      ),
      master: MasterSettings(volume: 1.0, pan: 0, compression: 0.36),
    );
  }
}
