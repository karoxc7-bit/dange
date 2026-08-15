/// Default noise-cancellation knobs. Kept in one place so presets, the web
/// engine bridge and the FFmpeg path all agree on the neutral starting point.
const kNoiseDefaults = <String, double>{
  'reduction': 0.78,
  'threshold': 0.45,
  'sensitivity': 0.55,
  'voiceProtect': 0.82,
  'wind': 0.35,
  'hiss': 0.4,
  'artifact': 0.6,
  // Stored as 0/1 because knobs are a double map.
  'aiSmart': 1.0,
};

class EffectModuleSettings {
  bool enabled;
  double gainDb;
  Map<String, double> knobs;

  EffectModuleSettings({
    this.enabled = false,
    this.gainDb = 0,
    Map<String, double>? knobs,
  }) : knobs = knobs ?? {};

  EffectModuleSettings copyWith({
    bool? enabled,
    double? gainDb,
    Map<String, double>? knobs,
  }) {
    return EffectModuleSettings(
      enabled: enabled ?? this.enabled,
      gainDb: gainDb ?? this.gainDb,
      knobs: knobs ?? Map<String, double>.from(this.knobs),
    );
  }
}

class MasterSettings {
  double volume; // 0..1.5
  double pan; // -1..1
  double compression; // 0..1

  MasterSettings({
    this.volume = 1.0,
    this.pan = 0.0,
    this.compression = 0.35,
  });

  MasterSettings copyWith({
    double? volume,
    double? pan,
    double? compression,
  }) {
    return MasterSettings(
      volume: volume ?? this.volume,
      pan: pan ?? this.pan,
      compression: compression ?? this.compression,
    );
  }
}

class ProjectEffects {
  EffectModuleSettings noise;
  EffectModuleSettings reverb;
  EffectModuleSettings echo;
  EffectModuleSettings bass;
  EffectModuleSettings treble;
  MasterSettings master;

  ProjectEffects({
    EffectModuleSettings? noise,
    EffectModuleSettings? reverb,
    EffectModuleSettings? echo,
    EffectModuleSettings? bass,
    EffectModuleSettings? treble,
    MasterSettings? master,
  })  :         noise = noise ??
            EffectModuleSettings(
              enabled: true,
              gainDb: -34,
              knobs: Map<String, double>.from(kNoiseDefaults),
            ),
        echo = echo ??
            EffectModuleSettings(
              enabled: false,
              gainDb: 0,
              knobs: {'feedback': 0.58, 'time': 0.55, 'level': 0.72},
            ),
        reverb = reverb ??
            EffectModuleSettings(
              enabled: false,
              gainDb: 0,
              knobs: {'size': 0.4, 'mix': 0.25, 'decay': 0.45},
            ),
        bass = bass ??
            EffectModuleSettings(
              enabled: true,
              gainDb: 4,
              knobs: {'lowMid': 0.5, 'bassFreq': 0.35, 'bass': 0.6},
            ),
        treble = treble ??
            EffectModuleSettings(
              enabled: true,
              gainDb: 2,
              knobs: {'highMid': 0.5, 'brilliance': 0.45},
            ),
        master = master ?? MasterSettings();

  ProjectEffects copy() {
    return ProjectEffects(
      noise: noise.copyWith(knobs: Map.from(noise.knobs)),
      reverb: reverb.copyWith(knobs: Map.from(reverb.knobs)),
      echo: echo.copyWith(knobs: Map.from(echo.knobs)),
      bass: bass.copyWith(knobs: Map.from(bass.knobs)),
      treble: treble.copyWith(knobs: Map.from(treble.knobs)),
      master: master.copyWith(),
    );
  }
}
