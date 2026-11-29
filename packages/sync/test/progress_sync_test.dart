import 'dart:io';

import 'package:modoo_sync/modoo_sync.dart';
import 'package:test/test.dart';

ProgressEntry _entry(String title, {int chapter = 0, int offset = 0, DateTime? at}) =>
    ProgressEntry(
      title: title,
      chapterIndex: chapter,
      charOffset: offset,
      revision: 1,
      updatedAt: at ?? DateTime.utc(2026, 11, 29, 10),
    );

void main() {
  group('mergeEntries', () {
    test('keeps books only one side knows', () {
      final merged = ProgressSync.mergeEntries(
        local: <String, ProgressEntry>{'山': _entry('山')},
        remote: <String, ProgressEntry>{'海': _entry('海')},
      );
      expect(merged.keys, containsAll(<String>['山', '海']));
    });

    test('newer timestamp wins for the same book', () {
      final merged = ProgressSync.mergeEntries(
        local: <String, ProgressEntry>{
          '山': _entry('山', chapter: 1, at: DateTime.utc(2026, 11, 29, 9)),
        },
        remote: <String, ProgressEntry>{
          '山': _entry('山', chapter: 4, at: DateTime.utc(2026, 11, 29, 11)),
        },
      );
      expect(merged['山']!.chapterIndex, 4);
    });

    test('equal timestamps fall back to the higher revision', () {
      final DateTime stamp = DateTime.utc(2026, 11, 29, 10);
      final merged = ProgressSync.mergeEntries(
        local: <String, ProgressEntry>{
          '山': ProgressEntry(
            title: '山',
            chapterIndex: 2,
            charOffset: 0,
            revision: 1,
            updatedAt: stamp,
          ),
        },
        remote: <String, ProgressEntry>{
          '山': ProgressEntry(
            title: '山',
            chapterIndex: 3,
            charOffset: 0,
            revision: 7,
            updatedAt: stamp,
          ),
        },
      );
      expect(merged['山']!.chapterIndex, 3);
    });
  });

  group('ProgressSync against a live server', () {
    final String? baseUrl = Platform.environment['MODOO_DAV_URL'];
    final bool enabled = baseUrl != null && baseUrl.isNotEmpty;

    test(
      'uploads local progress and merges what the server already had',
      () async {
        // A unique device id keeps the test independent of leftovers from an
        // earlier run against the same server.
        final String device = 'demo-${DateTime.now().microsecondsSinceEpoch}';
        final _MemoryStore store = _MemoryStore(<ProgressEntry>[_entry('山', chapter: 1)]);
        final WebDavClient client = WebDavClient(
          baseUrl: '$baseUrl/shared',
          username: Platform.environment['MODOO_DAV_USER'] ?? '',
          password: Platform.environment['MODOO_DAV_PASS'] ?? '',
        );
        addTearDown(client.close);

        final ProgressSync sync = ProgressSync(
          client: client,
          store: store,
          deviceId: device,
          clock: () => DateTime.utc(2026, 11, 29, 12),
        );

        final ProgressSyncResult result = await sync.sync();
        expect(result.remote, isFalse);
        expect(result.uploaded, 1);
        expect(result.revision, 1);

        final String? raw = await client.getText('modoo_reader/progress/$device.json');
        expect(raw, isNotNull);
        final ProgressDocument document = ProgressDocument.decode(raw!);
        expect(document.deviceId, device);
        expect(document.entries.keys, <String>['山']);

        // A second round merges to the same content, so it must not write:
        // the revision stays where it was.
        final ProgressSyncResult again = await sync.sync();
        expect(again.remote, isTrue);
        expect(again.revision, 1);
        expect(again.uploaded, 0);
        expect(again.downloaded, 0);
        expect(store.applied, isEmpty);
      },
      skip: enabled ? false : 'set MODOO_DAV_URL to run against a live server',
    );
  });
}

final class _MemoryStore implements ProgressSyncStore {
  _MemoryStore(this.entries);

  final List<ProgressEntry> entries;
  final List<List<ProgressEntry>> applied = <List<ProgressEntry>>[];

  @override
  Future<List<ProgressEntry>> readEntries() async => entries;

  @override
  Future<void> applyEntries(List<ProgressEntry> merged) async {
    applied.add(merged);
    entries
      ..clear()
      ..addAll(merged);
  }
}
