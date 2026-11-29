@Tags(<String>['integration'])
library;

import 'dart:io';

import 'package:modoo_sync/modoo_sync.dart';
import 'package:test/test.dart';

/// Exercises the real HTTP path against a WebDAV server.
///
/// Skipped unless `MODOO_DAV_URL` is set, e.g.
/// `MODOO_DAV_URL=http://127.0.0.1:8899/dav MODOO_DAV_USER=dev MODOO_DAV_PASS=test-dev dart test -t integration`
void main() {
  final String? baseUrl = Platform.environment['MODOO_DAV_URL'];

  group('WebDavClient against a live server', () {
    late WebDavClient client;

    setUp(() {
      client = WebDavClient(
        baseUrl: baseUrl!,
        username: Platform.environment['MODOO_DAV_USER'] ?? '',
        password: Platform.environment['MODOO_DAV_PASS'] ?? '',
      );
    });

    tearDown(() => client.close());

    test('creates the collections, writes and reads a document back', () async {
      final ProgressDocument document = ProgressDocument(
        deviceId: 'device-a',
        revision: 1,
        updatedAt: DateTime.utc(2026, 11, 29, 12),
        entries: <String, ProgressEntry>{
          '夜色与破晓': ProgressEntry(
            title: '夜色与破晓',
            chapterIndex: 2,
            charOffset: 1400,
            revision: 1,
            updatedAt: DateTime.utc(2026, 11, 29, 12),
          ),
        },
      );

      await client.ensureCollection('/modoo_reader');
      await client.ensureCollection('/modoo_reader/progress');
      await client.putText(progressPath('device-a'), document.encode());

      final String? body = await client.getText(progressPath('device-a'));

      expect(body, isNotNull);
      final ProgressDocument read = ProgressDocument.decode(body!);
      expect(read.deviceId, 'device-a');
      expect(read.entries['夜色与破晓']!.charOffset, 1400);
    });

    test('reports a missing file as null instead of throwing', () async {
      expect(await client.getText(progressPath('no-such-device')), isNull);
    });

    test('an existing collection is not an error', () async {
      await client.ensureCollection('/modoo_reader');
      await client.ensureCollection('/modoo_reader');
    });
  }, skip: baseUrl == null ? 'MODOO_DAV_URL is not set' : null);
}
