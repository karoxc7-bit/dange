import 'sqlite_bootstrap_stub.dart'
    if (dart.library.io) 'sqlite_bootstrap_io.dart' as impl;

/// Call once from [main] before opening any database.
void bootstrapSqlite() => impl.bootstrapSqlite();
