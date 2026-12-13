import 'package:modoo_source_engine/modoo_source_engine.dart';
import 'package:test/test.dart';

const String _searchPage = '''
<html><head><title>搜索</title></head><body>
<div id="list">
  <a href="/book/1">山海经</a>
  <a href="/book/2">夜行记</a>
</div>
</body></html>
''';

SourceRule _rule({String outlineSelector = '@css:#list a'}) =>
    SourceRule.fromJson(<String, Object?>{
      'id': 'example.read',
      'name': 'Example',
      'baseUrl': 'https://example.com',
      'searchUrl': 'https://example.com/search?q={keyword}',
      'outlineSelector': outlineSelector,
      'chapterTextSelector': '@css:#content',
    });

void main() {
  group('SourceProbe', () {
    test('records the request it made and the results', () async {
      final SourceProbe probe = SourceProbe(rule: _rule(), fetch: (Uri url) async => _searchPage);

      final ProbeResult<List<SearchResult>> result = await probe.search('山 海');

      expect(result.isOk, isTrue);
      expect(result.value!.map((SearchResult r) => r.title), <String>['山海经', '夜行记']);
      final ProbeTrace trace = result.trace!;
      expect(trace.url.toString(), 'https://example.com/search?q=%E5%B1%B1%20%E6%B5%B7');
      expect(trace.characters, _searchPage.length);
      expect(trace.preview, startsWith('<html><head><title>搜索'));
    });

    test('keeps the trace when the selector matches nothing', () async {
      final SourceProbe probe = SourceProbe(
        rule: _rule(outlineSelector: '@css:#missing a'),
        fetch: (Uri url) async => _searchPage,
      );

      final ProbeResult<List<SearchResult>> result = await probe.search('x');

      expect(result.isOk, isTrue);
      expect(result.value, isEmpty);
      expect(result.trace, isNotNull);
    });

    test('reports a fetch failure with its message', () async {
      final SourceProbe probe = SourceProbe(
        rule: _rule(),
        fetch: (Uri url) async => throw StateError('connection refused'),
      );

      final ProbeResult<List<SearchResult>> result = await probe.search('x');

      expect(result.isOk, isFalse);
      expect(result.error, contains('connection refused'));
      expect(result.trace, isNull);
    });

    test('refuses a private host unless the caller opts in', () async {
      final SourceRule local = SourceRule.fromJson(<String, Object?>{
        'id': 'example.local',
        'name': 'Local',
        'baseUrl': 'http://127.0.0.1:8899',
        'searchUrl': 'http://127.0.0.1:8899/search?q={keyword}',
        'outlineSelector': '@css:#list a',
        'chapterTextSelector': '@css:#content',
      });
      final SourceProbe probe = SourceProbe(rule: local, fetch: (Uri url) async => _searchPage);

      final ProbeResult<List<SearchResult>> blocked = await probe.search('x');
      expect(blocked.isOk, isFalse);
      expect(blocked.error, contains('local address'));

      final SourceProbe allowed = SourceProbe(
        rule: local,
        fetch: (Uri url) async => _searchPage,
        allowPrivateHosts: true,
      );
      expect((await allowed.search('x')).isOk, isTrue);
    });
  });
}
