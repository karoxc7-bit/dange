import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/project_record.dart';

/// Portable Dengsazi project package (`.dang` = zip).
/// Contains `manifest.json` + optional `audio/<file>`.
class ProjectPackage {
  static const formatVersion = 1;
  static const extension = 'dang';
  /// Older exports kept for import compatibility.
  static const legacyExtension = 'dgsproj';
  static const mimeType = 'application/x-dang-project';

  /// Build a `.dang` zip on disk and return its absolute path.
  static Future<String> buildFile({
    required ProjectRecord project,
    String? audioAbsolutePath,
  }) async {
    final archive = Archive();

    final manifest = <String, dynamic>{
      'version': formatVersion,
      'app': 'dang',
      'name': project.name,
      'presetId': project.presetId,
      'sourceFileName': project.sourceFileName,
      'effectsJson': project.effectsJson,
      'exportedAt': DateTime.now().toIso8601String(),
      'hasAudio': false,
    };

    String? audioEntryName;
    if (audioAbsolutePath != null && audioAbsolutePath.isNotEmpty) {
      final audioFile = File(audioAbsolutePath);
      if (await audioFile.exists()) {
        final bytes = await audioFile.readAsBytes();
        final base = p.basename(
          project.sourceFileName ?? audioAbsolutePath,
        );
        audioEntryName = 'audio/$base';
        archive.addFile(ArchiveFile(audioEntryName, bytes.length, bytes));
        manifest['hasAudio'] = true;
        manifest['audioEntry'] = audioEntryName;
        manifest['sourceFileName'] = base;
      }
    }

    final manifestBytes =
        utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest));
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );

    final encoded = ZipEncoder().encode(archive);
    if (encoded.isEmpty) {
      throw StateError('Failed to build project package');
    }

    final tmp = await getTemporaryDirectory();
    final safe = project.name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    final name = safe.isEmpty ? 'project' : safe;
    final outPath = p.join(
      tmp.path,
      '${name}_${project.id}.$extension',
    );
    await File(outPath).writeAsBytes(encoded, flush: true);
    return outPath;
  }

  /// Unpack a `.dang` / legacy `.dgsproj` / `.zip` into a temp folder.
  static Future<UnpackedProject> unpack(String packagePath) async {
    final bytes = await File(packagePath).readAsBytes();
    return unpackBytes(bytes);
  }

  static Future<UnpackedProject> unpackBytes(Uint8List bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? manifestFile;
    ArchiveFile? audioFile;
    String? audioName;

    for (final f in archive.files) {
      if (!f.isFile) continue;
      final name = f.name.replaceAll('\\', '/');
      if (name == 'manifest.json' || name.endsWith('/manifest.json')) {
        manifestFile = f;
      } else if (name.startsWith('audio/')) {
        audioFile = f;
        audioName = p.basename(name);
      }
    }

    if (manifestFile == null) {
      throw StateError('Invalid project package: missing manifest.json');
    }

    final raw = utf8.decode(manifestFile.content as List<int>);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final name = map['name'] as String? ?? 'Imported project';
    final effectsJson = map['effectsJson'] as String? ?? '{}';
    final presetId = map['presetId'] as String?;
    final sourceFileName =
        map['sourceFileName'] as String? ?? audioName;

    String? extractedAudioPath;
    if (audioFile != null) {
      final tmp = await getTemporaryDirectory();
      final dest = p.join(
        tmp.path,
        'dengsazi_import_${DateTime.now().millisecondsSinceEpoch}',
        sourceFileName ?? audioName ?? 'audio.bin',
      );
      await File(dest).parent.create(recursive: true);
      await File(dest).writeAsBytes(audioFile.content as List<int>, flush: true);
      extractedAudioPath = dest;
    }

    return UnpackedProject(
      name: name,
      effectsJson: effectsJson,
      presetId: presetId,
      sourceFileName: sourceFileName,
      audioPath: extractedAudioPath,
    );
  }
}

class UnpackedProject {
  const UnpackedProject({
    required this.name,
    required this.effectsJson,
    this.presetId,
    this.sourceFileName,
    this.audioPath,
  });

  final String name;
  final String effectsJson;
  final String? presetId;
  final String? sourceFileName;
  final String? audioPath;
}
