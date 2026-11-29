import 'dart:io';

import 'package:modoo_sync/modoo_sync.dart';
import 'package:test/test.dart';

AnnotationEntry _entry(
  String title, {
  int chapter = 0,
  int start = 0,
  String body = '想法',
  bool highlighted = false,
  DateTime? at,
}) => AnnotationEntry(
  title: title,
  chapterIndex: chapter,
  startOffset: start,
  endOffset: start + 20,
  excerpt: '摘录',
  body: body,
  highlighted: highlighted,
  updatedAt: at ?? DateTime.utc(2026, 11, 29, 10),
);

void main() {
  group('AnnotationDocument', () {
    test('round-trips through json', () {
      final AnnotationDocument document = AnnotationDocument(
        deviceId: 'n1',
        revision: 2,
        updatedAt: DateTime.utc(2026, 11, 29, 10),
        entries: <String, AnnotationEntry>{
          '山#0#4': _entry('山', start: 4, highlighted: true, body: ''),
        },
      );
      final AnnotationDocument decoded = AnnotationDocument.decode(document.encode());
      expect(decoded.deviceId, 'n1');
      expect(decoded.entries['山#0#4']!.highlighted, isTrue);
      expect(decoded.entries['山#0#4']!.body, isEmpty);
    });
  });

  group('AnnotationSync.mergeEntries', () {
    test('unions both sides', () {
      final merged = AnnotationSync.mergeEntries(
        local: <String, AnnotationEntry>{'山#0#1': _entry('山', start: 1)},
        remote: <String, AnnotationEntry>{'海#0#2': _entry('海', start: 2)},
      );
      expect(merged.length, 2);
    });

    test('newer body wins for the same paragraph', () {
      final merged = AnnotationSync.mergeEntries(
        local: <String, AnnotationEntry>{
          '山#0#1': _entry('山', start: 1, body: '旧', at: DateTime.utc(2026, 11, 29, 9)),
        },
        remote: <String, AnnotationEntry>{
          '山#0#1': _entry('山', start: 1, body: '新', at: DateTime.utc(2026, 11, 29, 11)),
        },
      );
      expect(merged['山#0#1']!.body, '新');
    });
  });

  group('AnnotationSync against a live server', () {
    final String? baseUrl = Platform.environment['MODOO_DAV_URL'];
    final bool enabled = baseUrl != null && baseUrl.isNotEmpty;

    test(
      'uploads notes as a new file and keeps each note once',
      () async {
        final String device = 'notes-${DateTime.now().microsecondsSinceEpoch}';
        final _MemoryStore store = _MemoryStore(<AnnotationEntry>[
          _entry('山', start: 9, body: '第一处'),
        ]);
        final WebDavClient client = WebDavClient(
          baseUrl: '$baseUrl/notes',
          username: Platform.environment['MODOO_DAV_USER'] ?? '',
          password: Platform.environment['MODOO_DAV_PASS'] ?? '',
        );
        addTearDown(client.close);

        final AnnotationSync sync = AnnotationSync(
          client: client,
          store: store,
          deviceId: device,
          clock: () => DateTime.utc(2026, 11, 29, 13),
        );

        final AnnotationSyncResult first = await sync.sync();
        expect(first.uploaded, 1);
        expect(first.revision, 1);

        final String? raw = await client.getText('modoo_reader/notes/$device.json');
        expect(raw, isNotNull);
        expect(AnnotationDocument.decode(raw!).entries['山#0#9']!.body, '第一处');

        final AnnotationSyncResult second = await sync.sync();
        expect(second.revision, 1);
        expect(second.uploaded, 0);
        expect(store.applied, isEmpty);
      },
      skip: enabled ? false : 'set MODOO_DAV_URL to run against a live server',
    );
  });
}

final class _MemoryStore implements AnnotationSyncStore {
  _MemoryStore(this.entries);

  final List<AnnotationEntry> entries;
  final List<List<AnnotationEntry>> applied = <List<AnnotationEntry>>[];

  @override
  Future<List<AnnotationEntry>> readEntries() async => entries;

  @override
  Future<void> applyEntries(List<AnnotationEntry> merged) async {
    applied.add(merged);
    entries
      ..clear()
      ..addAll(merged);
  }
}
