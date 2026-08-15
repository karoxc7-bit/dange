import '../models/project_record.dart';
import 'project_database_stub.dart'
    if (dart.library.io) 'project_database_io.dart' as impl;

/// Cross-platform project store. Mobile/desktop use SQLite; web is in-memory.
class ProjectDatabase {
  Future<void> init() => impl.initDb();

  Future<List<ProjectRecord>> listProjects() => impl.listProjects();

  Future<ProjectRecord?> getProject(int id) => impl.getProject(id);

  Future<ProjectRecord> createProject({
    required String name,
    required String effectsJson,
    String? presetId,
  }) =>
      impl.createProject(
        name: name,
        effectsJson: effectsJson,
        presetId: presetId,
      );

  Future<void> updateProject(ProjectRecord project) =>
      impl.updateProject(project);

  Future<void> deleteProject(int id) => impl.deleteProject(id);

  /// Copy [sourcePath] into the project's private folder; returns absolute path.
  Future<String> storeAudioFile({
    required int projectId,
    required String sourcePath,
    required String fileName,
  }) =>
      impl.storeAudioFile(
        projectId: projectId,
        sourcePath: sourcePath,
        fileName: fileName,
      );

  Future<String> storeAudioBytes({
    required int projectId,
    required List<int> bytes,
    required String fileName,
  }) =>
      impl.storeAudioBytes(
        projectId: projectId,
        bytes: bytes,
        fileName: fileName,
      );

  bool get isSupported => impl.isDbSupported;

  Future<bool> ensureReady() => impl.ensureDbReady();
}
