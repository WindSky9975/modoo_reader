/// The smallest plugin that does nothing useful on purpose.
///
/// It exists as a template: copy this directory, rename the package and the
/// manifest id, and you have a plugin the host will load. Everything else in
/// this SDK builds on the same three pieces — a `const` manifest, a
/// `register()` that binds services, and a `createPlugin()` the generated
/// registry calls.
///
/// It also declares two settings so the host's settings UI has something to
/// render: a plugin's settings are data, never widgets.
library;

import 'package:modoo_plugin_api/modoo_plugin_api.dart';

final class HelloPlugin implements ModooPlugin {
  const HelloPlugin();

  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'modoo.example.hello',
    name: 'Hello',
    version: '0.1.0',
    // Use the constant from the SDK this plugin was compiled against. A
    // hard-coded range goes silently incompatible the day the contract moves.
    sdkConstraint: ModooPluginApi.versionRange,
    settings: <PluginSetting>[
      BoolSetting(id: 'verbose', label: 'Log on every page turn'),
      SelectSetting(
        id: 'greeting',
        label: 'Greeting',
        options: <SelectOption>[
          SelectOption(value: 'formal', label: 'Hello'),
          SelectOption(value: 'casual', label: 'Hi'),
        ],
        defaultValue: 'formal',
      ),
    ],
  );

  @override
  Future<void> register(PluginContext context) async {
    // Registration runs on the startup path, so keep it cheap: no network, no
    // file scans, no waiting on anything that can be slow.
    //
    // Settings are read through `context.readSetting('<id>')`; this template
    // declares them but does not need their values, so it only logs.
    context.log('example_hello registered');
  }
}

ModooPlugin createPlugin() => const HelloPlugin();
