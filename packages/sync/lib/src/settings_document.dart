import 'dart:convert';

/// The reader settings of one device, as stored on the sync server.
///
/// Settings are a single value rather than a collection, so unlike progress,
/// bookmarks and notes there is nothing to union: the document with the newer
/// `updatedAt` wins whole. Keeping the payload as raw JSON means a server file
/// written by a newer build still round-trips fields this build does not know.
final class SettingsDocument {
  const SettingsDocument({
    required this.deviceId,
    required this.revision,
    required this.updatedAt,
    required this.settings,
  });

  static const int formatVersion = 1;

  final String deviceId;
  final int revision;
  final DateTime updatedAt;
  final Map<String, Object?> settings;

  String encode() => const JsonEncoder.withIndent('  ').convert(<String, Object?>{
    'format': formatVersion,
    'deviceId': deviceId,
    'revision': revision,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'settings': settings,
  });

  /// Tolerant by design: a hand-edited or older file must not throw here.
  static SettingsDocument decode(String raw) {
    final Object? decoded = jsonDecode(raw);
    final Map<String, Object?> json = decoded is Map<String, Object?>
        ? decoded
        : const <String, Object?>{};
    final Object? settings = json['settings'];
    return SettingsDocument(
      deviceId: switch (json['deviceId']) {
        final String value => value,
        _ => '',
      },
      revision: switch (json['revision']) {
        final int value => value,
        _ => 0,
      },
      updatedAt: switch (json['updatedAt']) {
        final String value =>
          DateTime.tryParse(value)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        _ => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      },
      settings: settings is Map<String, Object?> ? settings : const <String, Object?>{},
    );
  }
}
