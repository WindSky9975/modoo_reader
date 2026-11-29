import 'dart:convert';
import 'dart:io';

/// What went wrong while talking to the WebDAV server.
enum SyncErrorKind {
  /// The server answered with a status this client does not accept.
  status,

  /// The server could not be reached at all (DNS, TLS, timeout).
  network,

  /// The address or credentials are not usable.
  config,
}

/// Failure of one WebDAV call, with the status code when there was one.
final class SyncException implements Exception {
  const SyncException(this.kind, this.message, {this.statusCode});

  final SyncErrorKind kind;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'SyncException($kind, $message${statusCode == null ? '' : ', $statusCode'})';
}

/// The three verbs this app needs, and nothing else.
///
/// Deliberately hand-rolled instead of pulling in a WebDAV package: the surface
/// is PUT/GET/MKCOL, every mainstream server supports it, and a dependency here
/// would be a supply-chain risk for a feature that is off by default.
final class WebDavClient {
  WebDavClient({
    required this.baseUrl,
    required this.username,
    required this.password,
    HttpClient? http,
  }) : _http = http ?? HttpClient() {
    if (baseUrl.trim().isEmpty) {
      throw const SyncException(SyncErrorKind.config, 'baseUrl is empty');
    }
    final Uri? parsed = Uri.tryParse(baseUrl);
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      throw SyncException(SyncErrorKind.config, 'baseUrl is not a URL: $baseUrl');
    }
    if (parsed.scheme != 'https' && parsed.scheme != 'http') {
      throw SyncException(SyncErrorKind.config, 'unsupported scheme: ${parsed.scheme}');
    }
    _http.connectionTimeout = const Duration(seconds: 15);
  }

  final String baseUrl;
  final String username;
  final String password;
  final HttpClient _http;

  /// Absolute URI of [path] below [baseUrl].
  Uri uriFor(String path) {
    final Uri base = Uri.parse(baseUrl);
    final String basePath = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    final String child = path.startsWith('/') ? path : '/$path';
    return base.replace(path: '$basePath$child');
  }

  /// Uploads [body] as UTF-8 JSON text, overwriting whatever was there.
  Future<void> putText(String path, String body) async {
    final HttpClientRequest request = await _open('PUT', path);
    final List<int> bytes = utf8.encode(body);
    request.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
    request.headers.contentLength = bytes.length;
    request.add(bytes);
    await _expect(await _send(request), <int>{200, 201, 204}, path);
  }

  /// Returns the body, or null when the server says the file does not exist.
  Future<String?> getText(String path) async {
    final HttpClientRequest request = await _open('GET', path);
    final HttpClientResponse response = await _send(request);
    if (response.statusCode == 404) {
      await response.drain<void>();
      return null;
    }
    if (response.statusCode != 200) {
      await response.drain<void>();
      throw SyncException(
        SyncErrorKind.status,
        '$path answered ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    // The body is read here rather than through [_expect], which drains the
    // response and would leave the stream already listened to.
    return response.transform(utf8.decoder).join();
  }

  /// Creates the collection if it is missing; an existing one is not an error.
  Future<void> ensureCollection(String path) async {
    final HttpClientRequest request = await _open('MKCOL', path);
    final HttpClientResponse response = await _send(request);
    if (response.statusCode == 405) {
      // 405 = already exists, which is exactly what we want.
      await response.drain<void>();
      return;
    }
    await _expect(response, <int>{201, 200, 204}, path);
  }

  void close() => _http.close(force: true);

  Future<HttpClientRequest> _open(String method, String path) async {
    try {
      final HttpClientRequest request = await _http.openUrl(method, uriFor(path));
      // Basic auth over plain HTTP is only acceptable for a server on the same
      // machine; the settings screen refuses http:// unless the host is local.
      request.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      return request;
    } on SocketException catch (error) {
      throw SyncException(SyncErrorKind.network, error.message);
    } on HttpException catch (error) {
      throw SyncException(SyncErrorKind.network, error.message);
    }
  }

  Future<HttpClientResponse> _send(HttpClientRequest request) async {
    try {
      return await request.close();
    } on SocketException catch (error) {
      throw SyncException(SyncErrorKind.network, error.message);
    } on HandshakeException catch (error) {
      throw SyncException(SyncErrorKind.network, error.message);
    } on HttpException catch (error) {
      throw SyncException(SyncErrorKind.network, error.message);
    }
  }

  Future<void> _expect(HttpClientResponse response, Set<int> accepted, String path) async {
    if (accepted.contains(response.statusCode)) {
      await response.drain<void>();
      return;
    }
    // Drain so the connection can be reused; the body is not worth logging.
    await response.drain<void>();
    throw SyncException(
      SyncErrorKind.status,
      '$path answered ${response.statusCode}',
      statusCode: response.statusCode,
    );
  }

  String get _basicAuth {
    final String raw = '$username:$password';
    return 'Basic ${base64Encode(utf8.encode(raw))}';
  }
}
