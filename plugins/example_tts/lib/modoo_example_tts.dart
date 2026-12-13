/// modoo_reader plugin: example_tts.
library;

import 'package:modoo_plugin_api/modoo_plugin_api.dart';

import 'src/example_tts.dart';

export 'src/example_tts.dart';

/// Entry point consumed by tool/gen_registry.dart. Keep the signature stable.
ModooPlugin createPlugin() => ExampleTtsPlugin();
