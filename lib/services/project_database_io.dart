import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
// Keep sqflite imported so the Android/iOS MethodChannel plugin registers.
// ignore: unnecessary_import
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/project_record.dart';
import 'sqlite_bootstrap_io.dart' as boot;

bool _dbUsable = true;
String? lastDbError;
Database? _db;

bool get isDbSupported => _dbUsable;

/// Allow another open attempt after a previous failure (e.g. hot-restart race).
Future<bool> ensureDbReady() async {
  if (_db != null) {
    _dbUsable = true;
    return true;
  }
  _dbUsable = true;
  lastDbError = null;
  try {
    await _database();
    return true;
  } catch (e) {
    lastDbError = e.toString();
    return false;
  }
}

Future<Database> _database() async {
  if (_db != null) return _db!;

  boot.bootstrapSqlite();

  final docs = await getApplicationDocumentsDirectory();
  final path = p.join(docs.path, 'dengsazi', 'projects.db');
  await Directory(p.dirname(path)).create(recursive: true);

  try {
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE projects (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            source_file_name TEXT,
            audio_path TEXT,
            effects_json TEXT NOT NULL,
            preset_id TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_projects_updated ON projects(updated_at DESC)',
        );
      },
    );
    _dbUsable = true;
    lastDbError = null;
  } on MissingPluginException catch (e, st) {
    _dbUsable = false;
    _db = null;
    lastDbError = 'MissingPluginException';
    debugPrint('sqflite MissingPluginException: $e\n$st');
    // On desktop, force FFI even if something reset the factory.
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      try {
        _db = await openDatabase(
          path,
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE projects (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                source_file_name TEXT,
                audio_path TEXT,
                effects_json TEXT NOT NULL,
                preset_id TEXT,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL
              )
            ''');
            await db.execute(
              'CREATE INDEX idx_projects_updated ON projects(updated_at DESC)',
            );
          },
        );
        _dbUsable = true;
        lastDbError = null;
        return _db!;
      } catch (e2, st2) {
        _dbUsable = false;
        _db = null;
        lastDbError = e2.toString();
        debugPrint('sqflite FFI retry failed: $e2\n$st2');
        rethrow;
      }
    }
    rethrow;
  } catch (e, st) {
    _dbUsable = false;
    _db = null;
    lastDbError = e.toString();
    debugPrint('sqflite open failed: $e\n$st');
    rethrow;
  }
  return _db!;
}

Future<void> initDb() async {
  await ensureDbReady();
}

Future<List<ProjectRecord>> listProjects() async {
  final ok = await ensureDbReady();
  if (!ok) return const [];
  try {
    final db = await _database();
    final rows = await db.query('projects', orderBy: 'updated_at DESC');
    return rows.map(ProjectRecord.fromMap).toList();
  } catch (_) {
    return const [];
  }
}

Future<ProjectRecord?> getProject(int id) async {
  final ok = await ensureDbReady();
  if (!ok) return null;
  final db = await _database();
  final rows = await db.query(
    'projects',
    where: 'id = ?',
    whereArgs: [id],
    limit: 1,
  );
  if (rows.isEmpty) return null;
  return ProjectRecord.fromMap(rows.first);
}

Future<ProjectRecord> createProject({
  required String name,
  required String effectsJson,
  String? presetId,
}) async {
  final ok = await ensureDbReady();
  if (!ok) {
    throw StateError(lastDbError ?? 'SQLite unavailable');
  }
  final db = await _database();
  final now = DateTime.now();
  final id = await db.insert('projects', {
    'name': name,
    'source_file_name': null,
    'audio_path': null,
    'effects_json': effectsJson,
    'preset_id': presetId,
    'created_at': now.millisecondsSinceEpoch,
    'updated_at': now.millisecondsSinceEpoch,
  });
  return ProjectRecord(
    id: id,
    name: name,
    effectsJson: effectsJson,
    presetId: presetId,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> updateProject(ProjectRecord project) async {
  final db = await _database();
  await db.update(
    'projects',
    {
      'name': project.name,
      'source_file_name': project.sourceFileName,
      'audio_path': project.audioPath,
      'effects_json': project.effectsJson,
      'preset_id': project.presetId,
      'updated_at': project.updatedAt.millisecondsSinceEpoch,
    },
    where: 'id = ?',
    whereArgs: [project.id],
  );
}

Future<void> deleteProject(int id) async {
  final db = await _database();
  await db.delete('projects', where: 'id = ?', whereArgs: [id]);
  final docs = await getApplicationDocumentsDirectory();
  final folder = Directory(p.join(docs.path, 'dengsazi', 'projects', '$id'));
  if (await folder.exists()) {
    await folder.delete(recursive: true);
  }
}

Future<Directory> _projectDir(int projectId) async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(
    p.join(docs.path, 'dengsazi', 'projects', '$projectId'),
  );
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir;
}

Future<String> storeAudioFile({
  required int projectId,
  required String sourcePath,
  required String fileName,
}) async {
  final dir = await _projectDir(projectId);
  final safeName =
      p.basename(fileName).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  final dest = p.join(dir.path, 'audio_$safeName');
  final src = File(sourcePath);
  if (!await src.exists()) {
    throw StateError('Source audio missing: $sourcePath');
  }
  await for (final entity in dir.list()) {
    if (entity is File && p.basename(entity.path).startsWith('audio_')) {
      try {
        await entity.delete();
      } catch (_) {}
    }
  }
  await src.copy(dest);
  return dest;
}

Future<String> storeAudioBytes({
  required int projectId,
  required List<int> bytes,
  required String fileName,
}) async {
  final dir = await _projectDir(projectId);
  final safeName =
      p.basename(fileName).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  final dest = p.join(dir.path, 'audio_$safeName');
  await for (final entity in dir.list()) {
    if (entity is File && p.basename(entity.path).startsWith('audio_')) {
      try {
        await entity.delete();
      } catch (_) {}
    }
  }
  await File(dest).writeAsBytes(bytes, flush: true);
  return dest;
}
