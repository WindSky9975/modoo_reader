import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modoo_core/modoo_core.dart';
import 'package:modoo_data/modoo_data.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_plugin_api/modoo_plugin_api.dart';
import 'package:modoo_plugin_host/modoo_plugin_host.dart';
import 'package:modoo_reader/src/app/app.dart';
import 'package:modoo_reader/src/providers/app_providers.dart';

void main() {
  testWidgets('app boots on an empty shelf and shows the empty state', (WidgetTester tester) async {
    final database = AppDatabase.memory();
    final registry = PluginRegistry(plugins: const <ModooPlugin>[], logger: const SilentLogger());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          pluginRegistryProvider.overrideWithValue(registry),
          initialReaderSettingsProvider.overrideWithValue(ReaderSettings.defaults),
          settingsRepositoryProvider.overrideWithValue(DriftSettingsRepository(database)),
        ],
        child: const ModooApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Widget tests run with the default en_US locale, so assert the English
    // strings; packages/l10n covers the zh translation separately.
    expect(find.text('No books yet'), findsOneWidget);
    expect(find.text('Import book'), findsOneWidget);

    // Unmount inside the test so drift cancels its stream queries while the
    // fake-async zone is still active; otherwise it leaves a pending timer.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await database.close();
  });

  testWidgets('shelf lists a book and removes it after confirmation', (WidgetTester tester) async {
    final database = AppDatabase.memory();
    final repository = DriftBookRepository(database);
    await repository.insert(
      Book(
        id: 0,
        title: 'A Test Book',
        formatId: 'txt',
        filePath: '/tmp/a-test-book.txt',
        fileSizeBytes: 42,
        addedAt: DateTime.utc(2026),
        chapterCount: 3,
      ),
    );
    final registry = PluginRegistry(plugins: const <ModooPlugin>[], logger: const SilentLogger());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          pluginRegistryProvider.overrideWithValue(registry),
          initialReaderSettingsProvider.overrideWithValue(ReaderSettings.defaults),
          settingsRepositoryProvider.overrideWithValue(DriftSettingsRepository(database)),
        ],
        child: const ModooApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('A Test Book'), findsOneWidget);
    expect(find.text('TXT · 3 chapters'), findsOneWidget);

    // Long pressing a tile starts a selection; the shelf only loses the book
    // once the selection is moved to the trash.
    await tester.longPress(find.text('A Test Book'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('A Test Book'), findsNothing);
    expect(find.text('No books yet'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await database.close();
  });

  testWidgets('deleted books wait in the trash until they are restored', (
    WidgetTester tester,
  ) async {
    final database = AppDatabase.memory();
    final repository = DriftBookRepository(database);
    await repository.insert(
      Book(
        id: 0,
        title: 'A Test Book',
        formatId: 'txt',
        filePath: '/tmp/a-test-book.txt',
        fileSizeBytes: 42,
        addedAt: DateTime.utc(2026),
        chapterCount: 3,
      ),
    );
    await repository.softDeleteMany(<int>[1]);
    final registry = PluginRegistry(plugins: const <ModooPlugin>[], logger: const SilentLogger());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          pluginRegistryProvider.overrideWithValue(registry),
          initialReaderSettingsProvider.overrideWithValue(ReaderSettings.defaults),
          settingsRepositoryProvider.overrideWithValue(DriftSettingsRepository(database)),
        ],
        child: const ModooApp(),
      ),
    );
    await tester.pumpAndSettle();

    // The shelf hides the deleted book, so the empty state is what shows up.
    expect(find.text('No books yet'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trash'));
    await tester.pumpAndSettle();

    expect(find.text('A Test Book'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();

    // Restoring empties the trash again; the book is back on the shelf.
    expect(find.text('The trash is empty'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await database.close();
  });

  testWidgets('the shelf is announced as a list of buttons', (WidgetTester tester) async {
    final database = AppDatabase.memory();
    await DriftBookRepository(database).insert(
      Book(
        id: 0,
        title: 'A Test Book',
        formatId: 'txt',
        filePath: '/tmp/a-test-book.txt',
        fileSizeBytes: 42,
        addedAt: DateTime.utc(2026),
        chapterCount: 3,
      ),
    );
    final registry = PluginRegistry(plugins: const <ModooPlugin>[], logger: const SilentLogger());
    final SemanticsHandle handle = tester.ensureSemantics();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          pluginRegistryProvider.overrideWithValue(registry),
          initialReaderSettingsProvider.overrideWithValue(ReaderSettings.defaults),
          settingsRepositoryProvider.overrideWithValue(DriftSettingsRepository(database)),
        ],
        child: const ModooApp(),
      ),
    );
    await tester.pumpAndSettle();

    // TalkBack reads the cover's own text through the tile, so the label has to
    // carry the title and the format rather than a bare "button".
    expect(
      tester.getSemantics(find.text('A Test Book')),
      isSemantics(label: 'A Test Book\nTXT · 3 chapters', isButton: true),
    );

    handle.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await database.close();
  });

  testWidgets('the shelf survives a 2x system text scale', (WidgetTester tester) async {
    final database = AppDatabase.memory();
    await DriftBookRepository(database).insert(
      Book(
        id: 0,
        title: 'A Test Book',
        formatId: 'txt',
        filePath: '/tmp/a-test-book.txt',
        fileSizeBytes: 42,
        addedAt: DateTime.utc(2026),
        chapterCount: 3,
      ),
    );
    final registry = PluginRegistry(plugins: const <ModooPlugin>[], logger: const SilentLogger());
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          pluginRegistryProvider.overrideWithValue(registry),
          initialReaderSettingsProvider.overrideWithValue(ReaderSettings.defaults),
          settingsRepositoryProvider.overrideWithValue(DriftSettingsRepository(database)),
        ],
        child: const ModooApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Nothing may overflow: a RenderFlex overflow throws in a test and would
    // also clip the title for users who need the larger type.
    expect(tester.takeException(), isNull);
    expect(find.text('A Test Book'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await database.close();
  });
}
