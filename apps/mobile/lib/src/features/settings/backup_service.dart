import 'dart:convert';
import 'dart:io';

import 'package:modoo_data/modoo_data.dart';
import 'package:path/path.dart' as p;

/// Format version written into the manifest; bump it when the layout of a
/// backup changes so an old app refuses a new backup instead of guessing.
const int backupFormatVersion = 1;

const String backupDatabaseName = 'modoo_reader.sqlite';
const String backupManifestName = 'manifest.json';

/// The 16 byte header every SQLite 3 database starts with.
const List<int> sqliteHeader = <int>[
  0x53,
  0x51,
  0x4c,
  0x69,
  0x74,
  0x65,
  0x20,
  0x66,
  0x6f,
  0x72,
  0x6d,
  0x61,
  0x74,
  0x20,
  0x33,
  0x00,
];

/// What an exported backup contains, shown back to the user.
final class BackupInfo {
  const BackupInfo({
    required this.directory,
    required this.databasePath,
    required this.bookCount,
    required this.sizeBytes,
    required this.exportedAt,
  });

  final Directory directory;
  final String databasePath;
  final int bookCount;
  final int sizeBytes;
  final DateTime exportedAt;
}

/// Copies the library database into a folder the user picked, and restores it.
///
/// The whole library (books, chapters, progress, bookmarks, notes, reading
/// sessions, reader settings) already lives in one SQLite file, so a backup is
/// that file plus a manifest. A zip would only add a dependency.
final class BackupService {
  const BackupService({required this.database, required this.databaseFile});

  final AppDatabase database;
  final File databaseFile;

  /// Writes a timestamped backup folder inside [target].
  ///
  /// The write-ahead log is checkpointed first: copied as-is, a database whose
  /// newest rows still sit in `-wal` would restore as an older library.
  Future<BackupInfo> export(Directory target, {DateTime? now}) async {
    final DateTime stamp = now ?? DateTime.now();
    final Directory directory = Directory(
      p.join(target.path, 'modoo_reader-backup-${_stamp(stamp)}'),
    );
    await directory.create(recursive: true);

    await database.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');

    final int bookCount = await _countBooks();
    final File copy = File(p.join(directory.path, backupDatabaseName));
    await databaseFile.copy(copy.path);

    final File manifest = File(p.join(directory.path, backupManifestName));
    await manifest.writeAsString(
      const JsonEncoder.withIndent('  ').convert(<String, Object?>{
        'format': backupFormatVersion,
        'schemaVersion': database.schemaVersion,
        'exportedAt': stamp.toUtc().toIso8601String(),
        'bookCount': bookCount,
        'database': backupDatabaseName,
      }),
    );

    return BackupInfo(
      directory: directory,
      databasePath: copy.path,
      bookCount: bookCount,
      sizeBytes: await copy.length(),
      exportedAt: stamp,
    );
  }

  /// Replaces the live database with [backup].
  ///
  /// The caller owns the process lifecycle: the database is closed here, so the
  /// app has to restart before it touches the library again. The file that was
  /// live is kept as `<name>.before-restore-<stamp>` so a wrong restore is not
  /// a data loss event.
  Future<File> restore(File backup, {DateTime? now}) async {
    if (!await _looksLikeSqlite(backup)) {
      throw const FormatException('not an SQLite database');
    }
    final DateTime stamp = now ?? DateTime.now();
    final File previous = File('${databaseFile.path}.before-restore-${_stamp(stamp)}');

    await database.close();
    if (await databaseFile.exists()) {
      await databaseFile.copy(previous.path);
    }
    await backup.copy(databaseFile.path);
    // A stale log from the replaced library would be replayed on top of the
    // restored file and silently mix the two.
    for (final String suffix in <String>['-wal', '-shm']) {
      final File sidecar = File('${databaseFile.path}$suffix');
      if (await sidecar.exists()) {
        await sidecar.delete();
      }
    }
    return previous;
  }

  Future<bool> _looksLikeSqlite(File file) async {
    if (!await file.exists()) return false;
    final int length = await file.length();
    if (length < sqliteHeader.length) return false;
    final List<int> head = await file
        .openRead(0, sqliteHeader.length)
        .expand((List<int> c) => c)
        .toList();
    for (int i = 0; i < sqliteHeader.length; i++) {
      if (head[i] != sqliteHeader[i]) return false;
    }
    return true;
  }

  Future<int> _countBooks() async {
    // Read through the raw row instead of a typed query: the app package does
    // not depend on drift directly.
    final Map<String, Object?> row =
        (await database.customSelect('SELECT COUNT(*) AS n FROM books').getSingle()).data;
    return (row['n'] as int?) ?? 0;
  }

  static String _stamp(DateTime value) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${value.year}${two(value.month)}${two(value.day)}-'
        '${two(value.hour)}${two(value.minute)}${two(value.second)}';
  }
}
