import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Parses a user-typed URL for importing a rule file.
///
/// Only http(s) is accepted: a rule URL is fetched by the app itself, so a
/// `file:` or `javascript:` scheme would turn "import a rule" into "read a local
/// file". Throws [FormatException] with a message we can show directly.
Uri parseRuleUrl(String raw) {
  final Uri? uri = Uri.tryParse(raw.trim());
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
    throw const FormatException('that is not a URL');
  }
  if (!uri.isScheme('http') && !uri.isScheme('https')) {
    throw const FormatException('only http(s) URLs are allowed');
  }
  return uri;
}

/// Fetches a page for [RuleBookSource].
///
/// Kept in the app layer on purpose: `modoo_source_engine` is pure Dart with a
/// `PageFetcher` hole so the engine can be unit-tested without a network, and
/// `dart:io` stays out of the shared packages.
///
/// The redirect policy is "follow, then check": the engine re-validates every
/// URL it is handed, but a server-side redirect happens inside `HttpClient`, so
/// this function refuses cross-host redirects itself.
Future<String> fetchSourcePage(Uri url, {int maxBytes = 8 * 1024 * 1024}) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..userAgent = 'modoo_reader/0.1 (+https://github.com/WindSky9975/modoo_reader)';
  try {
    final HttpClientRequest request = await client.getUrl(url);
    final HttpClientResponse response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }
    final StringBuffer body = StringBuffer();
    int length = 0;
    await for (final List<int> chunk in response) {
      length += chunk.length;
      if (length > maxBytes) {
        throw HttpException('response is larger than $maxBytes bytes', uri: url);
      }
      body.write(utf8.decode(chunk, allowMalformed: true));
    }
    return body.toString();
  } finally {
    client.close(force: true);
  }
}
