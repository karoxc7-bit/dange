import 'dart:convert';

import 'effect_settings.dart';

/// Persisted studio project (SQLite row + optional local audio file).
class ProjectRecord {
  const ProjectRecord({
    required this.id,
    required this.name,
    required this.effectsJson,
    required this.createdAt,
    required this.updatedAt,
    this.sourceFileName,
    this.audioPath,
    this.presetId,
  });

  final int id;
  final String name;
  final String? sourceFileName;
  final String? audioPath;
  final String effectsJson;
  final String? presetId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasAudio => audioPath != null && audioPath!.isNotEmpty;

  ProjectRecord copyWith({
    int? id,
    String? name,
    String? sourceFileName,
    String? audioPath,
    String? effectsJson,
    String? presetId,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearAudio = false,
  }) {
    return ProjectRecord(
      id: id ?? this.id,
      name: name ?? this.name,
      sourceFileName: sourceFileName ?? this.sourceFileName,
      audioPath: clearAudio ? null : (audioPath ?? this.audioPath),
      effectsJson: effectsJson ?? this.effectsJson,
      presetId: presetId ?? this.presetId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'source_file_name': sourceFileName,
        'audio_path': audioPath,
        'effects_json': effectsJson,
        'preset_id': presetId,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory ProjectRecord.fromMap(Map<String, Object?> map) {
    return ProjectRecord(
      id: map['id'] as int,
      name: map['name'] as String? ?? 'Project',
      sourceFileName: map['source_file_name'] as String?,
      audioPath: map['audio_path'] as String?,
      effectsJson: map['effects_json'] as String? ?? '{}',
      presetId: map['preset_id'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map['created_at'] as int? ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        map['updated_at'] as int? ?? 0,
      ),
    );
  }
}

/// Encode / decode [ProjectEffects] for SQLite.
class EffectsCodec {
  static String encode(ProjectEffects e) {
    return jsonEncode({
      'noise': _module(e.noise),
      'reverb': _module(e.reverb),
      'echo': _module(e.echo),
      'bass': _module(e.bass),
      'treble': _module(e.treble),
      'master': {
        'volume': e.master.volume,
        'pan': e.master.pan,
        'compression': e.master.compression,
      },
    });
  }

  static ProjectEffects decode(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return ProjectEffects(
        noise: _readModule(map['noise'], fallbackEnabled: true),
        reverb: _readModule(map['reverb']),
        echo: _readModule(map['echo']),
        bass: _readModule(map['bass'], fallbackEnabled: true),
        treble: _readModule(map['treble'], fallbackEnabled: true),
        master: MasterSettings(
          volume: (map['master']?['volume'] as num?)?.toDouble() ?? 1.0,
          pan: (map['master']?['pan'] as num?)?.toDouble() ?? 0.0,
          compression:
              (map['master']?['compression'] as num?)?.toDouble() ?? 0.35,
        ),
      );
    } catch (_) {
      return ProjectEffects();
    }
  }

  static Map<String, dynamic> _module(EffectModuleSettings m) => {
        'enabled': m.enabled,
        'gainDb': m.gainDb,
        'knobs': m.knobs,
      };

  static EffectModuleSettings _readModule(
    dynamic raw, {
    bool fallbackEnabled = false,
  }) {
    if (raw is! Map) {
      return EffectModuleSettings(enabled: fallbackEnabled);
    }
    final knobsRaw = raw['knobs'];
    final knobs = <String, double>{};
    if (knobsRaw is Map) {
      knobsRaw.forEach((k, v) {
        if (v is num) knobs['$k'] = v.toDouble();
      });
    }
    return EffectModuleSettings(
      enabled: raw['enabled'] as bool? ?? fallbackEnabled,
      gainDb: (raw['gainDb'] as num?)?.toDouble() ?? 0,
      knobs: knobs,
    );
  }
}
