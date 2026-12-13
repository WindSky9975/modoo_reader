import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:modoo_core/modoo_core.dart';
import 'package:modoo_data/modoo_data.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_plugin_host/modoo_plugin_host.dart';
import 'package:modoo_reader_engine/modoo_reader_engine.dart';
import 'package:modoo_source_engine/modoo_source_engine.dart';
import 'package:modoo_ui/modoo_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/plugins/plugin_settings_store.dart';
import '../features/settings/backup_service.dart';

part 'app_providers.g.dart';

/// Opened once in `main` and overridden there.
@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) => throw UnimplementedError('override in main()');

/// Initialized once in `main` and overridden there.
@Riverpod(keepAlive: true)
PluginRegistry pluginRegistry(Ref ref) => throw UnimplementedError('override in main()');

/// Where imported book copies live; created in `main` and overridden there.
@Riverpod(keepAlive: true)
Directory libraryDirectory(Ref ref) => throw UnimplementedError('override in main()');

/// The SQLite file behind [appDatabaseProvider], set in `main`.
///
/// Backups and restores work on the file itself, and only `main` knows where
/// the platform put it.
@Riverpod(keepAlive: true)
File databaseFile(Ref ref) => throw UnimplementedError('override in main()');

/// Reader preferences as they were when the app started.
///
/// Loaded in `main` so the first frame already uses the saved theme instead of
/// flashing the default one, then overridden there.
@Riverpod(keepAlive: true)
ReaderSettings initialReaderSettings(Ref ref) => throw UnimplementedError('override in main()');

/// Single entry point to the shelf.
@Riverpod(keepAlive: true)
BookRepository bookRepository(Ref ref) => DriftBookRepository(ref.watch(appDatabaseProvider));

/// Exports and restores the library database.
@Riverpod(keepAlive: true)
BackupService backupService(Ref ref) => BackupService(
  database: ref.watch(appDatabaseProvider),
  databaseFile: ref.watch(databaseFileProvider),
);

/// Chapters of one book.
@Riverpod(keepAlive: true)
ChapterRepository chapterRepository(Ref ref) =>
    DriftChapterRepository(ref.watch(appDatabaseProvider));

/// Reading positions, one per book.
@Riverpod(keepAlive: true)
ProgressRepository progressRepository(Ref ref) =>
    DriftProgressRepository(ref.watch(appDatabaseProvider));

/// Persisted reader preferences.
@Riverpod(keepAlive: true)
SettingsRepository settingsRepository(Ref ref) =>
    DriftSettingsRepository(ref.watch(appDatabaseProvider));

/// Pagination cache; a miss only costs one re-layout.
@Riverpod(keepAlive: true)
PageLayoutRepository pageLayoutRepository(Ref ref) =>
    DriftPageLayoutRepository(ref.watch(appDatabaseProvider));

/// Saved spots inside books.
@Riverpod(keepAlive: true)
BookmarkRepository bookmarkRepository(Ref ref) =>
    DriftBookmarkRepository(ref.watch(appDatabaseProvider));

/// The reader's own paragraph notes.
@Riverpod(keepAlive: true)
AnnotationRepository annotationRepository(Ref ref) =>
    DriftAnnotationRepository(ref.watch(appDatabaseProvider));

/// Reading sessions, the raw material for the statistics screen.
@Riverpod(keepAlive: true)
StatsRepository statsRepository(Ref ref) => DriftStatsRepository(ref.watch(appDatabaseProvider));

/// WebDAV endpoint and credentials. Kept in `app_settings`, one JSON row.
@Riverpod(keepAlive: true)
SyncConfigRepository syncConfigRepository(Ref ref) =>
    DriftSyncConfigRepository(ref.watch(appDatabaseProvider));

/// The saved configuration, loaded once per launch.
@riverpod
Future<SyncConfig> syncConfig(Ref ref) => ref.watch(syncConfigRepositoryProvider).read();

/// Book-source rules as the user imported them (raw JSON text).
@Riverpod(keepAlive: true)
SourceRulesRepository sourceRulesRepository(Ref ref) =>
    DriftSourceRulesRepository(ref.watch(appDatabaseProvider));

/// Parsed rules, or an empty list when nothing was imported or the JSON is bad.
///
/// A malformed blob is not an error state: the screen still lets the user
/// re-import, and a thrown parse error would only hide the input box.
@riverpod
Future<List<SourceRule>> sourceRules(Ref ref) async {
  final String? raw = await ref.watch(sourceRulesRepositoryProvider).readRaw();
  if (raw == null || raw.trim().isEmpty) return const <SourceRule>[];
  try {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! List<Object?>) return const <SourceRule>[];
    return <SourceRule>[
      for (final Object? item in decoded)
        if (item is Map<String, Object?>) SourceRule.fromJson(item),
    ];
  } on Object {
    return const <SourceRule>[];
  }
}

/// Measured with `TextPainter`, so it has to run on the UI isolate.
@Riverpod(keepAlive: true)
TextLayoutEngine textLayoutEngine(Ref ref) => const TextPainterLayoutEngine();

/// Diagnostics channel; overridden in tests that want silence.
@Riverpod(keepAlive: true)
ModooLogger logger(Ref ref) => const DeveloperLogger();

/// Books on the shelf, live from the database.
@riverpod
Stream<List<Book>> books(Ref ref) => ref.watch(bookRepositoryProvider).watchAll();

/// Soft-deleted books, newest first.
@riverpod
Stream<List<Book>> deletedBooks(Ref ref) => ref.watch(bookRepositoryProvider).watchDeleted();

/// Chapters of one book, in order.
@riverpod
Future<List<Chapter>> chapters(Ref ref, int bookId) =>
    ref.watch(chapterRepositoryProvider).listForBook(bookId);

/// One book's metadata (title, encoding, chapter count).
@riverpod
Future<Book?> bookById(Ref ref, int bookId) => ref.watch(bookRepositoryProvider).findById(bookId);

/// Saved position of one book, if any.
@riverpod
Future<ReadingProgress?> readingProgress(Ref ref, int bookId) =>
    ref.watch(progressRepositoryProvider).read(bookId);

/// Bookmarks of one book, ordered by position.
@riverpod
Stream<List<Bookmark>> bookmarks(Ref ref, int bookId) =>
    ref.watch(bookmarkRepositoryProvider).watchForBook(bookId);

/// Paragraph notes of one book, ordered by position.
@riverpod
Stream<List<Annotation>> annotations(Ref ref, int bookId) =>
    ref.watch(annotationRepositoryProvider).watchForBook(bookId);

/// Every reading session, oldest first.
@riverpod
Stream<List<ReadingSession>> readingSessions(Ref ref) =>
    ref.watch(statsRepositoryProvider).watchAll();

/// Sessions folded into the numbers the statistics screen shows.
///
/// The fold runs in Dart so that changing how days are bucketed never needs a
/// database migration; a few thousand rows sum up in well under a millisecond.
///
/// This is an async provider on purpose: a synchronous provider that watches
/// the session stream keeps its listener alive while being torn down, which
/// hangs widget tests (and blocks the UI isolate on dispose in the app). An
/// async provider is disposed exactly like the stream it derives from.
@riverpod
Future<ReadingStats> readingStats(Ref ref) async {
  final List<ReadingSession> sessions = await ref.watch(readingSessionsProvider.future);
  return summarizeSessions(sessions, today: DateTime.now());
}

/// The whole book as text, decoded once and cached while reading.
///
/// Import always writes a UTF-8 copy (see `ImportService`), so this is a plain
/// decode; character offsets from the database index into this string.
@riverpod
Future<String> bookText(Ref ref, int bookId) async {
  final Book? book = await ref.watch(bookRepositoryProvider).findById(bookId);
  if (book == null) {
    throw StorageException('Book $bookId is not on the shelf');
  }
  final Uint8List bytes = await File(book.filePath).readAsBytes();
  return decodeText(bytes, TextEncoding.utf8);
}

/// Stable id of this installation, used to key synced progress.
///
/// TODO(M5): persist a generated UUID in app support storage instead of the
/// host name, so two devices with the same host name do not collide.
@Riverpod(keepAlive: true)
String deviceId(Ref ref) => 'device-${Platform.localHostname}';

/// Reader typography, persisted on every change.
///
/// Writes are fire-and-forget: a lost preference is a nuisance, a slider that
/// waits for SQLite is worse.
@Riverpod(keepAlive: true)
class ReaderSettingsController extends _$ReaderSettingsController {
  @override
  ReaderSettings build() => ref.watch(initialReaderSettingsProvider);

  void setFontSize(double value) => _update(state.copyWith(fontSize: value));

  void setLineHeight(double value) => _update(state.copyWith(lineHeight: value));

  void setThemeId(String themeId) => _update(state.copyWith(themeId: themeId));

  void setPageTurnId(String pageTurnId) => _update(state.copyWith(pageTurnId: pageTurnId));

  void setFontFamilyId(String fontFamilyId) => _update(state.copyWith(fontFamilyId: fontFamilyId));

  void setParagraphSpacing(double value) => _update(state.copyWith(paragraphSpacing: value));

  void setFirstLineIndent(double value) => _update(state.copyWith(firstLineIndent: value));

  void setHorizontalPadding(double value) => _update(state.copyWith(horizontalPadding: value));

  void setTextAlignId(String textAlignId) => _update(state.copyWith(textAlignId: textAlignId));

  void setPunctuationSqueeze(bool value) => _update(state.copyWith(punctuationSqueeze: value));

  /// Re-reads the stored settings, for when something else (sync) wrote them.
  ///
  /// `initialReaderSettingsProvider` is a value override installed at launch, so
  /// invalidating it cannot pick up a change made after startup; the controller
  /// has to go back to the repository itself.
  Future<void> reload() async {
    final ReaderSettings stored = await ref.read(settingsRepositoryProvider).read();
    state = stored.normalized();
  }

  void _update(ReaderSettings next) {
    state = next.normalized();
    unawaited(ref.read(settingsRepositoryProvider).save(state).catchError((Object _) {}));
  }
}

/// Reading theme derived from the persisted settings.
@Riverpod(keepAlive: true)
AppThemeVariant appTheme(Ref ref) {
  final String id = ref.watch(readerSettingsControllerProvider).themeId;
  for (final AppThemeVariant variant in AppThemeVariant.values) {
    if (variant.name == id) return variant;
  }
  return AppThemeVariant.paper;
}

/// Storage for the settings plugins declare in their manifests.
@Riverpod(keepAlive: true)
PluginSettingsStore pluginSettingsStore(Ref ref) =>
    PluginSettingsStore(ref.watch(settingsRepositoryProvider));

/// Stored plugin settings, keyed by plugin id then setting id.
///
/// Writes go through the repository and land back in [state], so the plugins
/// page reflects a change without a restart; the registry itself only reads
/// settings once at startup, which the page says out loud.
@Riverpod(keepAlive: true)
class PluginSettingsController extends _$PluginSettingsController {
  @override
  Future<Map<String, Map<String, Object?>>> build() =>
      ref.watch(pluginSettingsStoreProvider).read();

  Future<void> setValue({
    required String pluginId,
    required String settingId,
    required Object? value,
  }) async {
    final PluginSettingsStore store = ref.read(pluginSettingsStoreProvider);
    await store.setValue(pluginId: pluginId, settingId: settingId, value: value);
    final Map<String, Map<String, Object?>> next = await store.read();
    if (!ref.mounted) return;
    state = AsyncData<Map<String, Map<String, Object?>>>(next);
  }
}
