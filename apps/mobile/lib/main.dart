import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_core/modoo_core.dart';
import 'package:modoo_data/modoo_data.dart';
import 'package:modoo_plugin_host/modoo_plugin_host.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'src/app/app.dart';
import 'src/features/plugins/plugin_settings_store.dart';
import 'src/plugins/registry.g.dart';
import 'src/providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const logger = DeveloperLogger();
  final supportDir = await getApplicationSupportDirectory();
  final databaseFile = File(p.join(supportDir.path, 'modoo_reader.sqlite'));
  final database = AppDatabase.openAt(databaseFile.path);

  // Imported books are copied into our own UTF-8 library, so the app never
  // depends on the picker's transient cache path staying alive.
  final libraryDir = Directory(p.join(supportDir.path, 'library'));
  await libraryDir.create(recursive: true);

  // Read once so the first frame already paints the saved theme and reader
  // does not reflow on open (a late reflow would drop the restored page).
  final settingsRepository = DriftSettingsRepository(database);
  final settings = await settingsRepository.read();

  // Plugins read their settings during registration, which happens before the
  // first frame, so the stored values have to be loaded first.
  final pluginSettings = await PluginSettingsStore(settingsRepository).read();

  final registry = PluginRegistry(
    plugins: buildPluginRegistry(),
    logger: logger,
    pluginSettings: pluginSettings,
  );
  await registry.initialize();

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        databaseFileProvider.overrideWithValue(databaseFile),
        pluginRegistryProvider.overrideWithValue(registry),
        libraryDirectoryProvider.overrideWithValue(libraryDir),
        initialReaderSettingsProvider.overrideWithValue(settings),
        settingsRepositoryProvider.overrideWithValue(settingsRepository),
      ],
      child: const ModooApp(),
    ),
  );
}
