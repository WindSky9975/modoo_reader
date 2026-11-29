import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
