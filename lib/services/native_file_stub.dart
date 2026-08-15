import 'dart:typed_data';

Future<String> writeTempBytes(Uint8List bytes, String name) async {
  throw UnsupportedError('Native file IO not available on web');
}

Future<Uint8List> readFileBytes(String path) async {
  throw UnsupportedError('Native file IO not available on web');
}

Future<String> writeDocumentsFile(Uint8List bytes, String relativePath) async {
  throw UnsupportedError('Native file IO not available on web');
}

Future<void> writeAbsolutePath(String path, Uint8List bytes) async {
  throw UnsupportedError('Native file IO not available on web');
}

Future<bool> fileExists(String path) async => false;

bool get canUseNativeFiles => false;

Future<String?> materializePickedPath({
  required String name,
  String? path,
  Uint8List? bytes,
}) async =>
    path;
