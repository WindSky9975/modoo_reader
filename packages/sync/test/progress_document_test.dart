import 'package:modoo_sync/modoo_sync.dart';
import 'package:test/test.dart';

void main() {
  final DateTime now = DateTime.utc(2026, 11, 29, 12);

  ProgressEntry entry(String title, {int chapterIndex = 0, int charOffset = 0, int revision = 1}) =>
      ProgressEntry(
        title: title,
        chapterIndex: chapterIndex,
        charOffset: charOffset,
        revision: revision,
        updatedAt: now,
      );

  ProgressDocument document({
    String deviceId = 'device-a',
    int revision = 1,
    DateTime? updatedAt,
    Map<String, ProgressEntry>? entries,
  }) => ProgressDocument(
    deviceId: deviceId,
    revision: revision,
    updatedAt: updatedAt ?? now,
    entries: entries ?? <String, ProgressEntry>{'夜色与破晓': entry('夜色与破晓')},
  );

  group('ProgressDocument', () {
    test('round-trips through JSON', () {
      final ProgressDocument source = document(
        entries: <String, ProgressEntry>{
          '夜色与破晓': entry('夜色与破晓', chapterIndex: 3, charOffset: 2400, revision: 7),
        },
      );

      final ProgressDocument copy = ProgressDocument.decode(source.encode());

      expect(copy.deviceId, 'device-a');
      expect(copy.revision, 1);
      expect(copy.updatedAt, now);
      expect(copy.entries.length, 1);
      expect(copy.entries['夜色与破晓']!.chapterIndex, 3);
      expect(copy.entries['夜色与破晓']!.charOffset, 2400);
      expect(copy.entries['夜色与破晓']!.revision, 7);
    });

    test('tolerates a document without entries', () {
      final ProgressDocument copy = ProgressDocument.decode(
        '{"format":1,"deviceId":"x","revision":2,"updatedAt":"2026-11-29T12:00:00.000Z"}',
      );

      expect(copy.entries, isEmpty);
      expect(copy.revision, 2);
    });
  });

  group('mergeProgress', () {
    test('uploads the local copy when there is nothing remote', () {
      final ProgressDocument merged = mergeProgress(local: document(), now: now);

      expect(merged.revision, 2);
      expect(merged.updatedAt, now);
    });

    test('takes the remote copy when its revision is ahead', () {
      final ProgressDocument merged = mergeProgress(
        local: document(revision: 2),
        remote: document(deviceId: 'device-b', revision: 5),
        now: now,
      );

      expect(merged.deviceId, 'device-b');
      expect(merged.revision, 5);
    });

    test('bumps the local copy above the remote revision', () {
      final ProgressDocument merged = mergeProgress(
        local: document(revision: 6),
        remote: document(deviceId: 'device-b', revision: 4),
        now: now,
      );

      expect(merged.deviceId, 'device-a');
      expect(merged.revision, 5);
      expect(merged.updatedAt, now);
    });

    test('keeps both entry sets when revision and timestamp tie', () {
      final ProgressDocument merged = mergeProgress(
        local: document(
          revision: 3,
          entries: <String, ProgressEntry>{'甲': entry('甲', chapterIndex: 1)},
        ),
        remote: document(
          deviceId: 'device-b',
          revision: 3,
          entries: <String, ProgressEntry>{'乙': entry('乙', chapterIndex: 2)},
        ),
        now: now,
      );

      expect(merged.revision, 4);
      expect(merged.entries.keys, containsAll(<String>['甲', '乙']));
    });
  });

  group('WebDavClient.uriFor', () {
    test('keeps the base path and joins the child', () {
      final WebDavClient client = WebDavClient(
        baseUrl: 'https://dav.example.com/remote.php/dav/files/me',
        username: 'me',
        password: 'secret',
      );
      addTearDown(client.close);

      expect(
        client.uriFor(progressPath('device-a')).toString(),
        'https://dav.example.com/remote.php/dav/files/me/modoo_reader/progress/device-a.json',
      );
      expect(client.uriFor('/x').toString(), 'https://dav.example.com/remote.php/dav/files/me/x');
    });

    test('rejects an empty or non-http base url', () {
      expect(
        () => WebDavClient(baseUrl: '  ', username: 'me', password: ''),
        throwsA(isA<SyncException>()),
      );
      expect(
        () => WebDavClient(baseUrl: 'ftp://example.com/dav', username: 'me', password: ''),
        throwsA(
          isA<SyncException>().having(
            (SyncException error) => error.kind,
            'kind',
            SyncErrorKind.config,
          ),
        ),
      );
    });
  });
}
