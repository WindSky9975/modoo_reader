import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_sync/modoo_sync.dart';

/// Maps reader settings between the database row and the sync document.
///
/// The stored JSON is passed through unchanged in both directions: this build
/// does not need to understand a field to carry it to the other device.
final class RepositorySettingsStore implements SettingsSyncStore {
  RepositorySettingsStore(this._settings);

  final SettingsRepository _settings;

  /// Written by [DriftSettingsRepository.save]; absent on rows saved before the
  /// sync existed, which reads as "very old" and therefore loses to the server.
  static const String updatedAtKey = '_updatedAt';

  @override
  Future<SettingsSnapshot?> read() async {
    final Map<String, Object?>? raw = await _settings.readRaw();
    if (raw == null) return null;
    return SettingsSnapshot(
      settings: <String, Object?>{
        for (final MapEntry<String, Object?> entry in raw.entries)
          if (entry.key != updatedAtKey) entry.key: entry.value,
      },
      updatedAt: switch (raw[updatedAtKey]) {
        final String value =>
          DateTime.tryParse(value)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        _ => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      },
    );
  }

  @override
  Future<void> apply(Map<String, Object?> settings) => _settings.saveRaw(<String, Object?>{
    ...settings,
    updatedAtKey: DateTime.now().toUtc().toIso8601String(),
  });
}
