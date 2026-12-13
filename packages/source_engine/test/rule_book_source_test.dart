import 'package:modoo_core/modoo_core.dart';
import 'package:modoo_source_engine/modoo_source_engine.dart';
import 'package:test/test.dart';

const String _searchPage = '''
<html><head><title>搜索</title></head><body>
<div id="list">
  <a href="/book/1">山海经</a>
  <a href="/book/2">  夜行记  </a>
</div>
</body></html>
''';

const String _outlinePage = '''
<html><head><title>山海经</title></head><body>
<div id="list">
  <a href="/chapter/1">第一章 起点</a>
  <a href="/chapter/2">第二章 归来</a>
</div>
</body></html>
''';

const String _chapterPage = '''
<html><body>
<div id="content">
  <p>他站在门口。</p>
  <p>风从北面吹来。<br>他关上了门。</p>
  <script>window.track = 1;</script>
  <style>p{color:red}</style>
</div>
</body></html>
''';

RuleBookSource _source({
  String outlineSelector = '@css:#list a',
  String chapterTextSelector = '@css:#content',
  required Future<String> Function(Uri) fetch,
  Set<String>? allowedHosts,
  int maxDocumentBytes = 8 * 1024 * 1024,
}) => RuleBookSource(
  rule: SourceRule.fromJson(<String, Object?>{
    'id': 'example.read',
    'name': 'Example',
    'baseUrl': 'https://example.com',
    'searchUrl': 'https://example.com/search?q={keyword}&page={page}',
    'outlineSelector': outlineSelector,
    'chapterTextSelector': chapterTextSelector,
  }),
  fetch: fetch,
  allowedHosts: allowedHosts,
  maxDocumentBytes: maxDocumentBytes,
);

void main() {
  group('RuleBookSource.search', () {
    test('turns links into results and expands the template', () async {
      final List<Uri> seen = <Uri>[];
      final RuleBookSource source = _source(
        fetch: (Uri url) async {
          seen.add(url);
          return _searchPage;
        },
      );

      final List<SearchResult> results = await source.search('山海 经', page: 2);

      expect(
        seen.single.toString(),
        'https://example.com/search?q=%E5%B1%B1%E6%B5%B7%20%E7%BB%8F&page=2',
      );
      expect(results.map((SearchResult result) => result.title), <String>['山海经', '夜行记']);
      expect(results.first.bookUrl, 'https://example.com/book/1');
    });

    test('drops entries without a title', () async {
      final RuleBookSource source = _source(
        fetch: (Uri url) async => '<div id="list"><a href="/a"> </a><a href="/b">书</a></div>',
      );
      final List<SearchResult> results = await source.search('x');
      expect(results, hasLength(1));
      expect(results.single.bookUrl, 'https://example.com/b');
    });
  });

  group('RuleBookSource.outline', () {
    test('lists chapters in page order with absolute urls', () async {
      final RuleBookSource source = _source(fetch: (Uri url) async => _outlinePage);
      final BookOutline outline = await source.outline('https://example.com/book/1');
      expect(outline.chapters.map((OutlineChapter c) => c.title), <String>['第一章 起点', '第二章 归来']);
      expect(outline.chapters.last.url, 'https://example.com/chapter/2');
      expect(outline.title, '第一章 起点');
    });
  });

  group('RuleBookSource.chapterText', () {
    test('keeps paragraphs, drops script and style', () async {
      final RuleBookSource source = _source(fetch: (Uri url) async => _chapterPage);
      final String text = await source.chapterText('https://example.com/chapter/1');
      expect(text, '他站在门口。\n风从北面吹来。\n他关上了门。');
      expect(text, isNot(contains('window.track')));
      expect(text, isNot(contains('color:red')));
    });

    test('fails when the selector matches nothing', () async {
      final RuleBookSource source = _source(
        chapterTextSelector: '@css:#missing',
        fetch: (Uri url) async => _chapterPage,
      );
      expect(source.chapterText('https://example.com/c'), throwsA(isA<SourceException>()));
    });
  });

  group('RuleBookSource guards', () {
    test('rejects private and non-http targets', () async {
      Future<String> never(Uri url) async => fail('should not fetch $url');

      final RuleBookSource local = RuleBookSource(
        rule: SourceRule.fromJson(<String, Object?>{
          'id': 'local',
          'name': 'Local',
          'baseUrl': 'http://127.0.0.1:8899',
          'searchUrl': 'http://127.0.0.1:8899/s?q={keyword}',
          'outlineSelector': '@css:a',
          'chapterTextSelector': '@css:#content',
        }),
        fetch: never,
      );
      expect(local.search('x'), throwsA(isA<SourceException>()));
    });

    test('refuses js selectors instead of returning nothing', () async {
      final RuleBookSource source = _source(
        chapterTextSelector: '@js:document.body.innerText',
        fetch: (Uri url) async => _chapterPage,
      );
      expect(source.chapterText('https://example.com/c'), throwsA(isA<SourceException>()));
    });

    test('caps oversized responses', () async {
      final RuleBookSource source = _source(
        maxDocumentBytes: 10,
        fetch: (Uri url) async => 'x' * 11,
      );
      expect(source.search('x'), throwsA(isA<SourceException>()));
    });

    test('honours the host allow list', () async {
      final RuleBookSource source = _source(
        allowedHosts: <String>{'other.example'},
        fetch: (Uri url) async => _searchPage,
      );
      expect(source.search('x'), throwsA(isA<SourceException>()));
    });
  });

  group('json selectors', () {
    test('reads dotted paths and indexes', () {
      final Object? body = decodeJsonBody('{"data":{"list":[{"name":"a"},{"name":"b"}]}}');
      expect(evaluateJsonPath(body, 'data.list[1].name'), 'b');
      expect(evaluateJsonPath(body, 'data.list[5].name'), isNull);
      expect(evaluateJsonPath(body, 'data.missing'), isNull);
    });

    test('reports invalid json as a source error', () {
      expect(() => decodeJsonBody('not json'), throwsA(isA<SourceException>()));
    });
  });

  group('json search', () {
    const String jsonBody =
        '{"page":1,"data":{"list":['
        '{"title":"山海异闻录","link":"/book/1"},'
        '{"title":"  ","link":"/book/blank"},'
        '{"title":"夜雨手记","link":"https://example.com/book/2"}]}}';

    RuleBookSource jsonSource({required String body}) => RuleBookSource(
      rule: SourceRule.fromJson(<String, Object?>{
        'id': 'example.json',
        'name': 'Json',
        'baseUrl': 'https://example.com',
        'searchUrl': 'https://example.com/api/search?q={keyword}',
        'outlineSelector': '@css:#unused',
        'chapterTextSelector': '@css:#content',
        'searchListSelector': '@json:data.list',
        'searchTitleSelector': '@json:title',
        'searchUrlSelector': '@json:link',
      }),
      fetch: (Uri url) async => body,
    );

    test('turns list items into results and resolves relative links', () async {
      final List<SearchResult> results = await jsonSource(body: jsonBody).search('山海');

      expect(results.map((SearchResult r) => r.title), <String>['山海异闻录', '夜雨手记']);
      expect(results.map((SearchResult r) => r.bookUrl), <String>[
        'https://example.com/book/1',
        'https://example.com/book/2',
      ]);
    });

    test('fails loudly when an item has a title but no link', () async {
      final RuleBookSource source = jsonSource(body: '{"data":{"list":[{"title":"只有标题"}]}}');
      expect(source.search('x'), throwsA(isA<SourceException>()));
    });

    test('fails loudly when the list path is not a list', () async {
      final RuleBookSource source = jsonSource(body: '{"data":{"list":{"title":"x"}}}');
      expect(source.search('x'), throwsA(isA<SourceException>()));
    });

    test('rejects a trio whose paths are not @json:', () async {
      final RuleBookSource source = RuleBookSource(
        rule: SourceRule.fromJson(<String, Object?>{
          'id': 'example.mixed',
          'name': 'Mixed',
          'baseUrl': 'https://example.com',
          'searchUrl': 'https://example.com/search?q={keyword}',
          'outlineSelector': '@css:#unused',
          'chapterTextSelector': '@css:#content',
          'searchListSelector': '@css:#list',
          'searchTitleSelector': '@json:title',
          'searchUrlSelector': '@json:link',
        }),
        fetch: (Uri url) async => jsonBody,
      );
      expect(source.search('x'), throwsA(isA<SourceException>()));
    });

    test('a partial trio is rejected at parse time', () {
      expect(
        () => SourceRule.fromJson(<String, Object?>{
          'id': 'example.partial',
          'name': 'Partial',
          'baseUrl': 'https://example.com',
          'searchUrl': 'https://example.com/search?q={keyword}',
          'outlineSelector': '@css:#list a',
          'chapterTextSelector': '@css:#content',
          'searchListSelector': '@json:data.list',
        }),
        throwsA(isA<ParseException>()),
      );
    });
  });
}
