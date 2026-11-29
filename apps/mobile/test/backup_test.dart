import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modoo_data/modoo_data.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:path/path.dart' as p;

import 'package:modoo_reader/src/features/settings/backup_service.dart';

void main() {
  late Directory workspace;

  setUp(() async {
    workspace = await Directory.systemTemp.createTemp('modoo_backup_test');
  });

  tearDown(() async {
    if (await workspace.exists()) {
      await workspace.delete(recursive: true);
    }
  });

  Future<File> seededDatabase(String name) async {
    final File file = File(p.join(workspace.path, name));
    final AppDatabase database = AppDatabase.openAt(file.path);
    await DriftBookRepository(database).insert(
      Book(
        id: 0,
        title: 'A Test Book',
        formatId: 'txt',
        filePath: '/tmp/a-test-book.txt',
        fileSizeBytes: 42,
        addedAt: DateTime.utc(2026),
        chapterCount: 3,
      ),
    );
    await database.close();
    return file;
  }

  test('export copies the database and records how many books it holds', () async {
    final File databaseFile = await seededDatabase('source.sqlite');
    final AppDatabase database = AppDatabase.openAt(databaseFile.path);
    final Directory target = Directory(p.join(workspace.path, 'export'))
      ..createSync(recursive: true);

    final BackupInfo info = await BackupService(
      database: database,
      databaseFile: databaseFile,
    ).export(target, now: DateTime(2026, 11, 29, 10, 30));

    expect(info.bookCount, 1);
    expect(p.basename(info.directory.path), 'modoo_reader-backup-20261129-103000');
    expect(info.sizeBytes, greaterThan(0));

    final File copiedDb = File(p.join(info.directory.path, backupDatabaseName));
    expect(await copiedDb.exists(), isTrue);

    final Map<String, Object?> manifest =
        jsonDecode(await File(p.join(info.directory.path, backupManifestName)).readAsString())
            as Map<String, Object?>;
    expect(manifest['format'], backupFormatVersion);
    expect(manifest['bookCount'], 1);
    expect(manifest['schemaVersion'], database.schemaVersion);

    // The copy has to be readable on its own: a checkpoint-less copy would
    // still be missing rows that sat in the write-ahead log.
    final AppDatabase restored = AppDatabase.openAt(copiedDb.path);
    expect(await DriftBookRepository(restored).watchAll().first, hasLength(1));
    await restored.close();
    await database.close();
  });

  test('restore refuses a file that is not a SQLite database', () async {
    final File databaseFile = await seededDatabase('source.sqlite');
    final AppDatabase database = AppDatabase.openAt(databaseFile.path);
    final File notADatabase = File(p.join(workspace.path, 'notes.txt'))..writeAsStringSync('hello');

    await expectLater(
      BackupService(
        database: database,
        databaseFile: databaseFile,
      ).restore(notADatabase, now: DateTime(2026, 11, 29)),
      throwsA(isA<FormatException>()),
    );

    await database.close();
  });

  test('restore replaces the live file and keeps the previous one', () async {
    final File databaseFile = await seededDatabase('live.sqlite');
    final File backupFile = await seededDatabase('older.sqlite');

    await BackupService(
      database: AppDatabase.openAt(databaseFile.path),
      databaseFile: databaseFile,
    ).restore(backupFile, now: DateTime(2026, 11, 29, 11, 0, 0));

    expect(
      await File('${databaseFile.path}.before-restore-20261129-110000').exists(),
      isTrue,
      reason: 'a wrong restore must not be a data loss event',
    );
    final AppDatabase reopened = AppDatabase.openAt(databaseFile.path);
    expect(await DriftBookRepository(reopened).watchAll().first, hasLength(1));
    await reopened.close();
  });
}
