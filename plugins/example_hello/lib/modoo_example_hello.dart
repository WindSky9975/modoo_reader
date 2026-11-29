/// The smallest plugin that does nothing useful on purpose.
///
/// It exists as a template: copy this directory, rename the package and the
/// manifest id, and you have a plugin the host will load. Everything else in
/// this SDK builds on the same three pieces — a `const` manifest, a
/// `register()` that binds services, and a `createPlugin()` the generated
/// registry calls.
library;

import 'package:modoo_plugin_api/modoo_plugin_api.dart';

final class HelloPlugin implements ModooPlugin {
  const HelloPlugin();

  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'modoo.example.hello',
    name: 'Hello',
    version: '0.1.0',
    // Same constraint as the SDK this plugin was compiled against; bump it
    // deliberately when a breaking change lands in plugin_api.
    sdkConstraint: '>=0.1.0 <1.0.0',
  );

  @override
  Future<void> register(PluginContext context) async {
    // Registration runs on the startup path, so keep it cheap: no network, no
    // file scans, no waiting on anything that can be slow.
    context.log('example_hello registered');
  }
}

ModooPlugin createPlugin() => const HelloPlugin();
