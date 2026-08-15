import '../models/project_record.dart';

bool get isDbSupported => false;

Future<void> initDb() async {}

Future<bool> ensureDbReady() async => false;

Future<List<ProjectRecord>> listProjects() async => const [];

Future<ProjectRecord?> getProject(int id) async => null;

Future<ProjectRecord> createProject({
  required String name,
  required String effectsJson,
  String? presetId,
}) async {
  throw UnsupportedError('Projects require a mobile/desktop build');
}

Future<void> updateProject(ProjectRecord project) async {}

Future<void> deleteProject(int id) async {}

Future<String> storeAudioFile({
  required int projectId,
  required String sourcePath,
  required String fileName,
}) async {
  throw UnsupportedError('Projects require a mobile/desktop build');
}

Future<String> storeAudioBytes({
  required int projectId,
  required List<int> bytes,
  required String fileName,
}) async {
  throw UnsupportedError('Projects require a mobile/desktop build');
}
