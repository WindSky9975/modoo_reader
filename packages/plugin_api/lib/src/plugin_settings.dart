/// Defaults and value resolution for [PluginSetting] declarations.
///
/// The host renders settings from data and stores the raw values, so both
/// sides need one definition of "what does a setting mean when the user never
/// touched it". Keeping that here — next to the declarations — means a plugin
/// author can unit test it without the app (CODE_STYLE §9.2).
library;

import 'plugin.dart';

/// Value [setting] takes when nothing was stored for it.
///
/// Integers fall back to their minimum, selects to their first option, text to
/// the empty string: every branch returns something a control can display
/// without special-casing null downstream.
Object? pluginSettingDefault(PluginSetting setting) {
  switch (setting) {
    case BoolSetting(:final bool defaultValue):
      return defaultValue;
    case IntSetting(:final int? defaultValue, :final int min, :final int max):
      return (defaultValue ?? min).clamp(min, max);
    case SelectSetting(:final String? defaultValue, :final List<SelectOption> options):
      if (defaultValue != null && options.any((SelectOption o) => o.value == defaultValue)) {
        return defaultValue;
      }
      return options.isEmpty ? null : options.first.value;
    case TextSetting(:final String? defaultValue):
      return defaultValue ?? '';
  }
}

/// Effective values for [declared], with [stored] applied where it is valid.
///
/// Unknown keys in [stored] are dropped: a plugin that renames or removes a
/// setting must not be haunted by old values. Values of the wrong type or out
/// of range fall back to the default instead of throwing, because stored JSON
/// may have been written by an older version of the plugin.
Map<String, Object?> resolvePluginSettings(
  List<PluginSetting> declared,
  Map<String, Object?> stored,
) {
  final Map<String, Object?> resolved = <String, Object?>{};
  for (final PluginSetting setting in declared) {
    resolved[setting.id] = _coerce(setting, stored[setting.id]) ?? pluginSettingDefault(setting);
  }
  return resolved;
}

Object? _coerce(PluginSetting setting, Object? raw) {
  switch (setting) {
    case BoolSetting():
      return raw is bool ? raw : null;
    case IntSetting(:final int min, :final int max):
      if (raw is int) return raw.clamp(min, max);
      if (raw is num) return raw.round().clamp(min, max);
      return null;
    case SelectSetting(:final List<SelectOption> options):
      return raw is String && options.any((SelectOption o) => o.value == raw) ? raw : null;
    case TextSetting():
      return raw is String ? raw : null;
  }
}
