import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_l10n/modoo_l10n.dart';
import 'package:modoo_plugin_api/modoo_plugin_api.dart';
import 'package:modoo_plugin_host/modoo_plugin_host.dart';
import 'package:modoo_ui/modoo_ui.dart';

import '../../providers/app_providers.dart';

/// Lists the plugins compiled into this build and edits the settings they
/// declare.
///
/// There is no plugin store and nothing to install: plugins ship inside the APK
/// (ADR-0001), so this page is a manifest viewer plus a generated settings form
/// — the app never needs a plugin-specific screen (CODE_STYLE §9.2).
class PluginsPage extends ConsumerWidget {
  const PluginsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PluginRegistry registry = ref.watch(pluginRegistryProvider);
    final Map<String, Map<String, Object?>> stored =
        ref.watch(pluginSettingsControllerProvider).value ?? const <String, Map<String, Object?>>{};
    final List<ModooPlugin> plugins = registry.plugins;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.pluginsTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: <Widget>[
          _Hint(text: context.l10n.pluginsHint),
          if (plugins.any((ModooPlugin p) => p.manifest.settings.isNotEmpty))
            _Hint(text: context.l10n.pluginsRestartHint, muted: true),
          for (final ModooPlugin plugin in plugins)
            _PluginCard(
              plugin: plugin,
              state: registry.stateOf(plugin.manifest.id),
              stored: stored[plugin.manifest.id] ?? const <String, Object?>{},
            ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontStyle: muted ? FontStyle.italic : null,
        ),
      ),
    );
  }
}

class _PluginCard extends ConsumerWidget {
  const _PluginCard({required this.plugin, required this.state, required this.stored});

  final ModooPlugin plugin;
  final PluginState state;
  final Map<String, Object?> stored;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PluginManifest manifest = plugin.manifest;
    final Map<String, Object?> effective = resolvePluginSettings(manifest.settings, stored);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(manifest.name, style: Theme.of(context).textTheme.titleMedium),
                  ),
                  Text(
                    _stateLabel(context, state),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: state == PluginState.active
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${manifest.id} · ${context.l10n.pluginsVersion(manifest.version)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (manifest.settings.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    context.l10n.pluginsSettingsEmpty,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else
                for (final PluginSetting setting in manifest.settings)
                  _SettingControl(
                    pluginId: manifest.id,
                    setting: setting,
                    value: effective[setting.id],
                  ),
            ],
          ),
        ),
      ),
    );
  }

  String _stateLabel(BuildContext context, PluginState state) => switch (state) {
    PluginState.active => context.l10n.pluginStateActive,
    PluginState.disabled => context.l10n.pluginStateDisabled,
    PluginState.incompatible => context.l10n.pluginStateIncompatible,
    PluginState.failed => context.l10n.pluginStateFailed,
  };
}

/// Renders one declared setting with the control its type asks for.
class _SettingControl extends ConsumerWidget {
  const _SettingControl({required this.pluginId, required this.setting, required this.value});

  final String pluginId;
  final PluginSetting setting;
  final Object? value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void save(Object? next) => ref
        .read(pluginSettingsControllerProvider.notifier)
        .setValue(pluginId: pluginId, settingId: setting.id, value: next);

    switch (setting) {
      case BoolSetting():
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(setting.label),
          value: value is bool ? value! as bool : false,
          onChanged: save,
        );
      case IntSetting(:final int min, :final int max):
        final int current = value is int ? value! as int : min;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text('${setting.label} · $current'),
            ),
            Slider(
              value: current.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max > min ? max - min : null,
              label: '$current',
              onChanged: (double next) => save(next.round()),
            ),
          ],
        );
      case SelectSetting(:final List<SelectOption> options):
        if (options.isEmpty) return const SizedBox.shrink();
        final String current = value is String && options.any((SelectOption o) => o.value == value)
            ? value! as String
            : options.first.value;
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(setting.label),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<String>(
                segments: <ButtonSegment<String>>[
                  for (final SelectOption option in options)
                    ButtonSegment<String>(value: option.value, label: Text(option.label)),
                ],
                selected: <String>{current},
                showSelectedIcon: false,
                onSelectionChanged: (Set<String> selection) => save(selection.first),
              ),
            ],
          ),
        );
      case TextSetting(:final bool multiline):
        return _TextSettingField(
          label: setting.label,
          initialValue: value is String ? value! as String : '',
          multiline: multiline,
          onSave: save,
        );
    }
  }
}

class _TextSettingField extends StatefulWidget {
  const _TextSettingField({
    required this.label,
    required this.initialValue,
    required this.multiline,
    required this.onSave,
  });

  final String label;
  final String initialValue;
  final bool multiline;
  final void Function(String value) onSave;

  @override
  State<_TextSettingField> createState() => _TextSettingFieldState();
}

class _TextSettingFieldState extends State<_TextSettingField> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: TextField(
        controller: _controller,
        maxLines: widget.multiline ? 3 : 1,
        decoration: InputDecoration(
          labelText: widget.label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: widget.onSave,
        onTapOutside: (PointerDownEvent _) {
          FocusScope.of(context).unfocus();
          widget.onSave(_controller.text);
        },
      ),
    );
  }
}
