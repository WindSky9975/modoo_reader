import 'package:modoo_domain/modoo_domain.dart';

/// Key under which plugin settings live in the `app_settings` table.
///
/// Plugin settings share the settings row with reader preferences because they
/// are the same kind of data — a JSON blob the app owns, not book content — and
/// one row keeps backup/restore and WebDAV sync working without a new table.
const String pluginSettingsKey = 'plugin_settings';

/// Reads and writes the `{pluginId: {settingId: value}}` map.
///
/// Values are stored as authored: bool, int or String. Validation happens on
/// read (`resolvePluginSettings`), so a plugin that removes a setting leaves a
/// harmless stale key rather than a migration problem.
final class PluginSettingsStore {
  PluginSettingsStore(this._settings);

  final SettingsRepository _settings;

  Future<Map<String, Map<String, Object?>>> read() async {
    final Map<String, Object?>? raw = await _settings.readRaw();
    final Object? stored = raw?[pluginSettingsKey];
    if (stored is! Map) return <String, Map<String, Object?>>{};
    final Map<String, Map<String, Object?>> result = <String, Map<String, Object?>>{};
    for (final MapEntry<Object?, Object?> entry in stored.entries) {
      final Object? value = entry.value;
      if (value is! Map) continue;
      result['${entry.key}'] = <String, Object?>{
        for (final MapEntry<Object?, Object?> setting in value.entries)
          '${setting.key}': setting.value,
      };
    }
    return result;
  }

  /// Stores [value] for one setting without touching the others.
  Future<void> setValue({
    required String pluginId,
    required String settingId,
    required Object? value,
  }) async {
    final Map<String, Map<String, Object?>> all = await read();
    final Map<String, Object?> plugin = <String, Object?>{
      ...all[pluginId] ?? const <String, Object?>{},
      settingId: value,
    };
    all[pluginId] = plugin;
    final Map<String, Object?> raw = await _settings.readRaw() ?? <String, Object?>{};
    await _settings.saveRaw(<String, Object?>{...raw, pluginSettingsKey: all});
  }
}
