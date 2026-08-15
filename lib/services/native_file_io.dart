import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

bool get canUseNativeFiles => true;

Future<bool> fileExists(String path) => File(path).exists();

/// Copy a picker result into the app sandbox so FFmpeg/just_audio can read it.
/// iOS Files/iCloud paths expire after the picker closes.
Future<String?> materializePickedPath({
  required String name,
  String? path,
  Uint8List? bytes,
}) async {
  if (path != null && path.isNotEmpty) {
    final src = File(path);
    if (await src.exists()) {
      if (Platform.isIOS) {
        final dir = await getTemporaryDirectory();
        final safeName = name.replaceAll(RegExp(r'[^\w.\-]+'), '_');
        final dest = p.join(
          dir.path,
          'ios_import_${DateTime.now().millisecondsSinceEpoch}_$safeName',
        );
        await src.copy(dest);
        return dest;
      }
      return path;
    }
  }
  if (bytes != null && bytes.isNotEmpty) {
    return writeTempBytes(bytes, name);
  }
  return path;
}

Future<String> writeTempBytes(Uint8List bytes, String name) async {
  final dir = await getTemporaryDirectory();
  final path = p.join(dir.path, name);
  await File(path).writeAsBytes(bytes, flush: true);
  return path;
}

Future<Uint8List> readFileBytes(String path) async {
  return File(path).readAsBytes();
}

Future<String> writeDocumentsFile(Uint8List bytes, String relativePath) async {
  final dir = await getApplicationDocumentsDirectory();
  final path = p.join(dir.path, relativePath);
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
  return path;
}

Future<void> writeAbsolutePath(String path, Uint8List bytes) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
}
