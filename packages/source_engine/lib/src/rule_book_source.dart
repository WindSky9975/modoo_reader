import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import 'book_source.dart';
import 'selector_expression.dart';
import 'source_rule.dart';

/// Fetches one page. Injected so the engine stays free of `dart:io` and can be
/// exercised purely in tests.
typedef PageFetcher = Future<String> Function(Uri url);

/// Raised when a rule cannot be evaluated against a page.
final class SourceException implements Exception {
  const SourceException(this.message);

  final String message;

  @override
  String toString() => 'SourceException: $message';
}

/// A [BookSource] backed by a JSON [SourceRule].
///
/// The engine does three things and nothing else: expand the URL template, run
/// the selector against the response, and turn elements into plain data. It
/// never decides what to do with that data — importing, storing and rendering
/// stay in the app.
///
/// **No `@js:` selector runs here.** The sandbox is a separate component; until
/// it exists, a rule that needs it is rejected at construction time rather than
/// silently producing empty results.
final class RuleBookSource implements BookSource {
  RuleBookSource({
    required this.rule,
    required PageFetcher fetch,
    Set<String>? allowedHosts,
    this.maxDocumentBytes = 8 * 1024 * 1024,
    this.allowPrivateHosts = false,
  }) : _fetch = fetch,
       _allowedHosts = allowedHosts,
       assert(maxDocumentBytes > 0);

  final SourceRule rule;
  final PageFetcher _fetch;

  /// Escape hatch for a loopback test server.
  ///
  /// Production builds leave this `false`: a rule pointing at `127.0.0.1` is
  /// how a malicious import would try to reach the device's own services. Only
  /// the debug build turns it on, to check a rule against a local fixture.
  final bool allowPrivateHosts;

  /// When non-null, only these hosts may be fetched. The app passes the host
  /// of the rule's own `baseUrl` plus anything the user explicitly allowed, so
  /// a rule cannot redirect the client at an internal address.
  final Set<String>? _allowedHosts;

  /// Hard cap on a response body; a rule that points at a huge page should fail
  /// fast instead of exhausting memory.
  final int maxDocumentBytes;

  @override
  String get id => '${rule.id}@${Uri.parse(rule.baseUrl).host}';

  @override
  String get name => rule.name;

  @override
  Future<List<SearchResult>> search(String keyword, {int page = 1}) async {
    final Uri url = _url(rule.searchUrl, keyword: keyword, page: page);
    if (rule.hasJsonSearch) return _searchJson(url);
    final SelectorExpression selector = _selector(rule.outlineSelector, 'outlineSelector');
    final String body = await _get(url);
    final List<SearchResult> results = <SearchResult>[
      for (final dom.Element element in _elements(body, selector))
        SearchResult(title: _textOf(element), bookUrl: _hrefOf(element, url)),
    ];
    return results.where((SearchResult result) => result.title.isNotEmpty).toList(growable: false);
  }

  /// Search over a JSON body using the optional selector trio.
  ///
  /// Kept separate from the HTML path because nothing is shared except the
  /// template expansion and the result type: JSON rules never touch the DOM.
  Future<List<SearchResult>> _searchJson(Uri url) async {
    final String listPath = _jsonPath(rule.searchListSelector, 'searchListSelector');
    final String titlePath = _jsonPath(rule.searchTitleSelector, 'searchTitleSelector');
    final String urlPath = _jsonPath(rule.searchUrlSelector, 'searchUrlSelector');
    final String body = await _get(url);
    final Object? root = decodeJsonBody(body);
    final Object? list = evaluateJsonPath(root, listPath);
    if (list is! List<Object?>) {
      throw SourceException('$listPath did not resolve to a list');
    }
    final List<SearchResult> results = <SearchResult>[];
    for (final Object? item in list) {
      final Object? title = evaluateJsonPath(item, titlePath);
      final Object? link = evaluateJsonPath(item, urlPath);
      if (title is! String || title.trim().isEmpty) continue;
      if (link is! String || link.trim().isEmpty) {
        throw SourceException('"${title.trim()}" has no link at $urlPath');
      }
      results.add(SearchResult(title: title.trim(), bookUrl: url.resolve(link.trim()).toString()));
    }
    return List<SearchResult>.unmodifiable(results);
  }

  /// Reads one of the JSON search paths, which must use the `@json:` prefix.
  String _jsonPath(String? raw, String field) {
    if (raw == null) throw SourceException('$field is missing');
    final SelectorExpression selector = SelectorExpression.parse(raw);
    if (selector.kind != SelectorKind.json) {
      throw SourceException('$field must use @json:, got ${raw.split(':').first}');
    }
    return selector.expression;
  }

  @override
  Future<BookOutline> outline(String bookUrl) async {
    final SelectorExpression selector = _selector(rule.outlineSelector, 'outlineSelector');
    final Uri url = _url(bookUrl);
    final String body = await _get(url);
    final List<OutlineChapter> chapters = <OutlineChapter>[
      for (final dom.Element element in _elements(body, selector))
        OutlineChapter(title: _textOf(element), url: _hrefOf(element, url)),
    ];
    final String title = chapters.isEmpty ? _documentTitle(body) : chapters.first.title;
    return BookOutline(title: title, chapters: chapters);
  }

  @override
  Future<String> chapterText(String chapterUrl) async {
    final SelectorExpression selector = _selector(rule.chapterTextSelector, 'chapterTextSelector');
    final Uri url = _url(chapterUrl);
    final String body = await _get(url);
    final List<dom.Element> matches = _elements(body, selector);
    if (matches.isEmpty) {
      throw const SourceException('chapterTextSelector matched nothing');
    }
    return _blockText(matches.first);
  }

  // --- URLs -------------------------------------------------------------

  Uri _url(String template, {String? keyword, int page = 1}) {
    final String expanded = template
        // `encodeComponent` keeps spaces as %20 instead of the `+` that form
        // encoding produces; both are valid, %20 is what readers expect.
        .replaceAll('{keyword}', Uri.encodeComponent(keyword ?? ''))
        .replaceAll('{page}', '$page');
    final Uri? url = Uri.tryParse(expanded);
    if (url == null) {
      throw SourceException('"$expanded" is not a URL');
    }
    _ensureAllowed(url);
    return url;
  }

  void _ensureAllowed(Uri url) {
    if (url.scheme != 'http' && url.scheme != 'https') {
      throw SourceException('only http(s) is allowed, got ${url.scheme}');
    }
    final Set<String>? allowed = _allowedHosts;
    if (allowed != null && !allowed.contains(url.host)) {
      throw SourceException('host ${url.host} is not allowed by this rule');
    }
    if (!allowPrivateHosts && _isPrivateHost(url.host)) {
      throw SourceException('refusing to fetch ${url.host}, it is a local address');
    }
  }

  static bool _isPrivateHost(String host) {
    if (host == 'localhost' || host == '127.0.0.1' || host == '::1') return true;
    final List<String> parts = host.split('.');
    if (parts.length != 4) return false;
    final int? first = int.tryParse(parts[0]);
    final int? second = int.tryParse(parts[1]);
    if (first == null || second == null) return false;
    if (first == 10) return true;
    if (first == 192 && second == 168) return true;
    if (first == 172 && second >= 16 && second <= 31) return true;
    if (first == 169 && second == 254) return true;
    return first == 0;
  }

  // --- Fetching ----------------------------------------------------------

  Future<String> _get(Uri url) async {
    final String body = await _fetch(url);
    if (body.length > maxDocumentBytes) {
      throw SourceException('response is larger than $maxDocumentBytes characters');
    }
    return body;
  }

  // --- Selectors ---------------------------------------------------------

  SelectorExpression _selector(String raw, String field) {
    final SelectorExpression selector = SelectorExpression.parse(raw);
    if (selector.requiresSandbox) {
      throw SourceException(
        '$field uses @js:, which needs the script sandbox; that is not enabled yet',
      );
    }
    return selector;
  }

  List<dom.Element> _elements(String body, SelectorExpression selector) {
    switch (selector.kind) {
      case SelectorKind.css:
        return html_parser.parse(body).querySelectorAll(selector.expression);
      case SelectorKind.regex:
        final RegExp pattern = RegExp(selector.expression);
        return <dom.Element>[
          for (final RegExpMatch match in pattern.allMatches(body))
            _RawElement(match.groupCount >= 1 ? (match.group(1) ?? '') : match.group(0) ?? ''),
        ];
      case SelectorKind.json:
        throw SourceException(
          '@json: selectors read fields, not elements; use the JSON search trio '
          '(searchListSelector / searchTitleSelector / searchUrlSelector)',
        );
      case SelectorKind.js:
        throw const SourceException('@js: never reaches this point');
    }
  }

  String _textOf(dom.Element element) => element.text.replaceAll(RegExp(r'\s+'), ' ').trim();

  String _hrefOf(dom.Element element, Uri base) {
    final String? href = element.attributes['href'];
    if (href == null || href.trim().isEmpty) {
      throw SourceException('"${_textOf(element)}" has no href');
    }
    return base.resolve(href.trim()).toString();
  }

  String _documentTitle(String body) {
    final dom.Element? title = html_parser.parse(body).querySelector('title');
    return title == null ? '' : _textOf(title);
  }

  /// Block aware text extraction: paragraphs and line breaks survive, while
  /// tags and script/style bodies do not.
  static String _blockText(dom.Element root) {
    const Set<String> blockTags = <String>{
      'p',
      'div',
      'section',
      'article',
      'br',
      'li',
      'ul',
      'ol',
      'tr',
      'td',
      'th',
      'h1',
      'h2',
      'h3',
      'h4',
      'h5',
      'h6',
      'blockquote',
      'pre',
      'figure',
      'hr',
    };
    const Set<String> skipTags = <String>{'script', 'style', 'head'};
    final StringBuffer buffer = StringBuffer();

    void walk(dom.Node node) {
      if (node is dom.Text) {
        buffer.write(node.text);
        return;
      }
      if (node is! dom.Element) return;
      final String tag = node.localName ?? '';
      if (skipTags.contains(tag)) return;
      final bool block = blockTags.contains(tag);
      if (block) buffer.write('\n');
      for (final dom.Node child in node.nodes) {
        walk(child);
      }
      if (block) buffer.write('\n');
    }

    walk(root);
    final List<String> lines = buffer
        .toString()
        .split('\n')
        .map((String line) => line.replaceAll(RegExp(r'[ \t\u3000]+'), ' ').trim())
        .toList(growable: false);
    final List<String> kept = <String>[
      for (final String line in lines)
        if (line.isNotEmpty) line,
    ];
    return kept.join('\n');
  }
}

/// Stands in for an element when the selector produced a string (regex).
final class _RawElement extends dom.Element {
  _RawElement(this._rawText) : super.tag('span');

  final String _rawText;

  @override
  String get text => _rawText;
}

/// Evaluates a `@json:` selector against a decoded JSON document.
///
/// Kept public because the search page of many sources is JSON rather than
/// HTML; the path syntax is `data.list[0].name` — dotted keys plus `[n]`
/// indexes, no wildcards.
Object? evaluateJsonPath(Object? root, String path) {
  Object? current = root;
  for (final String token in _jsonTokens(path)) {
    if (token.startsWith('[')) {
      final int index = int.parse(token.substring(1, token.length - 1));
      if (current is! List<Object?> || index < 0 || index >= current.length) return null;
      current = current[index];
    } else {
      if (current is! Map<String, Object?>) return null;
      current = current[token];
    }
  }
  return current;
}

Iterable<String> _jsonTokens(String path) sync* {
  for (final String part in path.split('.')) {
    final int bracket = part.indexOf('[');
    if (bracket < 0) {
      if (part.isNotEmpty) yield part;
      continue;
    }
    if (bracket > 0) yield part.substring(0, bracket);
    for (final String index in part.substring(bracket).split('[').skip(1)) {
      yield '[${index.replaceAll(']', '')}]';
    }
  }
}

/// Decodes a JSON body, raising [SourceException] instead of a format error so
/// a rule failure looks the same everywhere.
Object? decodeJsonBody(String body) {
  try {
    return jsonDecode(body);
  } on FormatException catch (error) {
    throw SourceException('response is not JSON: ${error.message}');
  }
}
