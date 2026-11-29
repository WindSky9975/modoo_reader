import 'dart:io';

import 'package:modoo_sync/modoo_sync.dart';
import 'package:test/test.dart';

BookmarkEntry _entry(String title, {int chapter = 0, int offset = 0, String? note, DateTime? at}) =>
    BookmarkEntry(
      title: title,
      chapterIndex: chapter,
      charOffset: offset,
      excerpt: '摘录',
      note: note,
      updatedAt: at ?? DateTime.utc(2026, 11, 29, 10),
    );

void main() {
  group('BookmarkDocument', () {
    test('round-trips through json', () {
      final BookmarkDocument document = BookmarkDocument(
        deviceId: 'd1',
        revision: 3,
        updatedAt: DateTime.utc(2026, 11, 29, 10),
        entries: <String, BookmarkEntry>{'山#0#12': _entry('山', offset: 12, note: '注意')},
      );
      final BookmarkDocument decoded = BookmarkDocument.decode(document.encode());
      expect(decoded.deviceId, 'd1');
      expect(decoded.revision, 3);
      expect(decoded.entries.keys, <String>['山#0#12']);
      expect(decoded.entries['山#0#12']!.note, '注意');
    });

    test('key joins title, chapter and offset', () {
      expect(_entry('山', chapter: 2, offset: 9).key, '山#2#9');
    });
  });

  group('BookmarkSync.mergeEntries', () {
    test('keeps bookmarks only one side knows', () {
      final merged = BookmarkSync.mergeEntries(
        local: <String, BookmarkEntry>{'山#0#1': _entry('山', offset: 1)},
        remote: <String, BookmarkEntry>{'海#0#2': _entry('海', offset: 2)},
      );
      expect(merged.keys, containsAll(<String>['山#0#1', '海#0#2']));
    });

    test('newer note wins for the same spot', () {
      final merged = BookmarkSync.mergeEntries(
        local: <String, BookmarkEntry>{
          '山#0#1': _entry('山', offset: 1, note: '旧', at: DateTime.utc(2026, 11, 29, 9)),
        },
        remote: <String, BookmarkEntry>{
          '山#0#1': _entry('山', offset: 1, note: '新', at: DateTime.utc(2026, 11, 29, 11)),
        },
      );
      expect(merged['山#0#1']!.note, '新');
    });
  });

  group('BookmarkSync against a live server', () {
    final String? baseUrl = Platform.environment['MODOO_DAV_URL'];
    final bool enabled = baseUrl != null && baseUrl.isNotEmpty;

    test(
      'uploads bookmarks once and stays quiet on the second round',
      () async {
        // Unique id per run: the test must not depend on files a previous run
        // left on the server.
        final String device = 'marks-${DateTime.now().microsecondsSinceEpoch}';
        final _MemoryStore store = _MemoryStore(<BookmarkEntry>[
          _entry('山', offset: 12, note: '第一处'),
        ]);
        final WebDavClient client = WebDavClient(
          baseUrl: '$baseUrl/marks',
          username: Platform.environment['MODOO_DAV_USER'] ?? '',
          password: Platform.environment['MODOO_DAV_PASS'] ?? '',
        );
        addTearDown(client.close);

        final BookmarkSync sync = BookmarkSync(
          client: client,
          store: store,
          deviceId: device,
          clock: () => DateTime.utc(2026, 11, 29, 12),
        );

        final BookmarkSyncResult first = await sync.sync();
        expect(first.uploaded, 1);
        expect(first.revision, 1);

        final String? raw = await client.getText('modoo_reader/bookmarks/$device.json');
        expect(raw, isNotNull);
        final BookmarkDocument document = BookmarkDocument.decode(raw!);
        expect(document.entries.keys, <String>['山#0#12']);
        expect(document.entries['山#0#12']!.note, '第一处');

        final BookmarkSyncResult second = await sync.sync();
        expect(second.revision, 1);
        expect(second.uploaded, 0);
        expect(second.downloaded, 0);
        expect(store.applied, isEmpty);
      },
      skip: enabled ? false : 'set MODOO_DAV_URL to run against a live server',
    );
  });
}

final class _MemoryStore implements BookmarkSyncStore {
  _MemoryStore(this.entries);

  final List<BookmarkEntry> entries;
  final List<List<BookmarkEntry>> applied = <List<BookmarkEntry>>[];

  @override
  Future<List<BookmarkEntry>> readEntries() async => entries;

  @override
  Future<void> applyEntries(List<BookmarkEntry> merged) async {
    applied.add(merged);
    entries
      ..clear()
      ..addAll(merged);
  }
}
