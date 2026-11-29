import 'annotation.dart';
import 'book.dart';
import 'bookmark.dart';
import 'chapter.dart';
import 'page_layout.dart';
import 'reader_settings.dart';
import 'reading_progress.dart';
import 'reading_session.dart';
import 'sync_config.dart';

/// Read/write contract for the shelf.
abstract interface class BookRepository {
  /// Emits on every change so the shelf never polls.
  Stream<List<Book>> watchAll();

  Future<Book?> findById(int id);

  /// Returns the new row id.
  Future<int> insert(Book book);

  Future<void> markOpened(int id, DateTime at);

  /// Soft delete: the row and the file stay until the user empties trash.
  Future<void> softDelete(int id);

  /// Soft deletes several books at once, for the shelf's selection mode.
  Future<void> softDeleteMany(List<int> ids);

  /// Emits the trash, newest deletion first.
  Stream<List<Book>> watchDeleted();

  /// Puts a soft-deleted book back on the shelf.
  Future<void> restore(int id);

  /// Removes the row and everything hanging off it. The caller owns the file.
  Future<void> purge(int id);
}

/// Read/write contract for chapters.
abstract interface class ChapterRepository {
  Future<List<Chapter>> listForBook(int bookId);

  Future<Chapter?> findAt(int bookId, int index);

  /// Replaces every chapter of [bookId] in one transaction.
  ///
  /// Used by import and by re-import after a parser upgrade; callers pass
  /// chapters in reading order and must not mix books.
  Future<void> replaceAll(int bookId, List<Chapter> chapters);
}

/// Read/write contract for reading position.
abstract interface class ProgressRepository {
  Future<ReadingProgress?> read(int bookId);

  /// Every stored position, for sync and for "continue reading" lists.
  Future<List<ReadingProgress>> listAll();

  /// Upserts and bumps [ReadingProgress.revision].
  Future<void> save(ReadingProgress progress);
}

/// WebDAV endpoint and credentials, stored with the other app settings.
abstract interface class SyncConfigRepository {
  Future<SyncConfig> read();

  Future<void> save(SyncConfig config);
}

/// Cache of pagination results, keyed by `(bookId, chapterIndex, layoutHash)`.
///
/// Every method must tolerate a cold cache: a miss is never an error.
abstract interface class PageLayoutRepository {
  Future<CachedPageLayout?> read({
    required int bookId,
    required int chapterIndex,
    required int layoutHash,
  });

  Future<void> write(CachedPageLayout layout);

  /// Called when a book is removed or re-imported: offsets may have changed.
  Future<void> deleteForBook(int bookId);

  /// Drops rows older than [before] so the cache cannot grow forever.
  Future<int> deleteOlderThan(DateTime before);
}

/// Saved spots inside one book.
///
/// Adding the same offset twice updates the note instead of duplicating the
/// row, so the reader can offer "bookmark this page" without checking first.
abstract interface class BookmarkRepository {
  Stream<List<Bookmark>> watchForBook(int bookId);

  /// Every bookmark, for sync and for export.
  Future<List<Bookmark>> listAll();

  /// Returns the row id, whether the row was inserted or updated.
  Future<int> add(Bookmark bookmark);

  Future<void> delete(int id);
}

/// Persisted reader preferences (font size, line height, theme, page turn).
abstract interface class SettingsRepository {
  Future<ReaderSettings> read();

  Future<void> save(ReaderSettings settings);

  /// The stored JSON as-is, for syncing.
  ///
  /// The sync layer ships this map to the server untouched so fields written by
  /// a newer build survive a round trip through this one.
  Future<Map<String, Object?>?> readRaw();

  /// Replaces the stored JSON wholesale (used when the server wins a round).
  Future<void> saveRaw(Map<String, Object?> values);
}

/// The reader's own paragraph notes ("段评" without the social part).
///
/// One note per paragraph: adding again for the same range replaces the body,
/// which keeps a long press from stacking duplicates on the same paragraph.
abstract interface class AnnotationRepository {
  Stream<List<Annotation>> watchForBook(int bookId);

  /// Every note, for sync and for export.
  Future<List<Annotation>> listAll();

  /// Returns the row id, whether the row was inserted or updated.
  Future<int> add(Annotation annotation);

  Future<void> delete(int id);
}

/// Append-only reading sessions, the raw material for [ReadingStats].
abstract interface class StatsRepository {
  Future<int> add(ReadingSession session);

  /// All sessions, oldest first. The statistics screen folds them in Dart,
  /// so changing how time is bucketed needs no migration.
  Stream<List<ReadingSession>> watchAll();
}

/// The book-source rules the user imported, stored as the original JSON text.
///
/// Deliberately untyped: parsing a rule belongs to `modoo_source_engine`, and a
/// rule the current engine cannot evaluate should stay readable so it can be
/// fixed after an upgrade instead of disappearing.
abstract interface class SourceRulesRepository {
  /// Raw JSON array text, or `null` when the user has not imported anything.
  Future<String?> readRaw();

  Future<void> saveRaw(String raw);
}
