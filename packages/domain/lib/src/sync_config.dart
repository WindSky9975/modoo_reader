/// Where the WebDAV server lives and who we are on it.
///
/// Stored as plain JSON in `app_settings`; a password in the app database is a
/// compromise this milestone accepts (see docs/DEVELOPMENT_PLAN.md §3.8) —
/// moving it to the platform keystore needs a plugin and belongs with the
/// release work.
final class SyncConfig {
  const SyncConfig({this.baseUrl = '', this.username = '', this.password = ''});

  final String baseUrl;
  final String username;
  final String password;

  static const SyncConfig empty = SyncConfig();

  /// Only an address is required; some servers allow anonymous PUT.
  bool get isConfigured => baseUrl.trim().isNotEmpty;

  SyncConfig copyWith({String? baseUrl, String? username, String? password}) => SyncConfig(
    baseUrl: baseUrl ?? this.baseUrl,
    username: username ?? this.username,
    password: password ?? this.password,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'baseUrl': baseUrl,
    'username': username,
    'password': password,
  };

  static SyncConfig fromJson(Map<String, Object?> json) => SyncConfig(
    baseUrl: json['baseUrl'] as String? ?? '',
    username: json['username'] as String? ?? '',
    password: json['password'] as String? ?? '',
  );
}
