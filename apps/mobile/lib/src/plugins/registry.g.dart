// GENERATED CODE - DO NOT MODIFY BY HAND.
//
// Regenerate with: dart run tool/gen_registry.dart
// Discovery rule: every plugins/* package whose pubspec.yaml depends
// on modoo_plugin_api must expose `ModooPlugin createPlugin()`
// from lib/<package_name>.dart.
library;

import 'package:modoo_plugin_api/modoo_plugin_api.dart';
import 'package:modoo_example_hello/modoo_example_hello.dart' as modoo_example_hello;
import 'package:modoo_example_tts/modoo_example_tts.dart' as modoo_example_tts;
import 'package:modoo_format_epub/modoo_format_epub.dart' as modoo_format_epub;
import 'package:modoo_format_html/modoo_format_html.dart' as modoo_format_html;
import 'package:modoo_format_markdown/modoo_format_markdown.dart' as modoo_format_markdown;
import 'package:modoo_format_txt/modoo_format_txt.dart' as modoo_format_txt;

/// Plugins compiled into this build, in registration order.
List<ModooPlugin> buildPluginRegistry() => <ModooPlugin>[
  modoo_example_hello.createPlugin(),
  modoo_example_tts.createPlugin(),
  modoo_format_epub.createPlugin(),
  modoo_format_html.createPlugin(),
  modoo_format_markdown.createPlugin(),
  modoo_format_txt.createPlugin(),
];
