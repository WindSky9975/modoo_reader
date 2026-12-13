import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_core/modoo_core.dart';
import 'package:modoo_data/modoo_data.dart';
import 'package:modoo_plugin_host/modoo_plugin_host.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'src/app/app.dart';
import 'src/features/plugins/plugin_settings_store.dart';
import 'src/features/reader/tts_audio_handler.dart';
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

  // The audio handler needs a container of its own: it outlives the widget tree
  // (it is what the notification talks to), so it cannot read the ProviderScope
  // that `runApp` builds later.
  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(database),
      databaseFileProvider.overrideWithValue(databaseFile),
      pluginRegistryProvider.overrideWithValue(registry),
      libraryDirectoryProvider.overrideWithValue(libraryDir),
      initialReaderSettingsProvider.overrideWithValue(settings),
      settingsRepositoryProvider.overrideWithValue(settingsRepository),
    ],
  );

  // Starting the service before `runApp` means the foreground notification can
  // appear even when the activity is not yet resumed, which is what Android 14
  // requires for a mediaPlayback service.
  await AudioService.init(
    builder: () => TtsAudioHandler(container),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.modooreader.tts',
      // Shown in Android's notification settings, which are not localized by
      // Flutter — the app ships Chinese first, so this string is Chinese too.
      androidNotificationChannelName: '听书',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
    ),
  );

  runApp(UncontrolledProviderScope(container: container, child: const ModooApp()));
}
