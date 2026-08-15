import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

bool _done = false;

void bootstrapSqlite() {
  if (_done) return;
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  _done = true;
}
