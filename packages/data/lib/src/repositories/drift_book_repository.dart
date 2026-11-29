import 'package:drift/drift.dart';
import 'package:modoo_domain/modoo_domain.dart';

import '../database/app_database.dart';
import '../database/tables.dart';

/// Drift-backed [BookRepository].
final class DriftBookRepository implements BookRepository {
  DriftBookRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Book>> watchAll() {
    final query = _db.select(_db.books)
      ..where((Books table) => table.deletedAt.isNull())
      ..orderBy(<OrderClauseGenerator<$BooksTable>>[
        (Books table) => OrderingTerm.desc(table.lastOpenedAt),
        (Books table) => OrderingTerm.asc(table.title),
      ]);
    return query.watch().map((List<BookRow> rows) => rows.map(_toEntity).toList(growable: false));
  }

  @override
  Future<Book?> findById(int id) async {
    final row = await (_db.select(
      _db.books,
    )..where((Books table) => table.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toEntity(row);
  }

  @override
  Future<int> insert(Book book) => _db
      .into(_db.books)
      .insert(
        BooksCompanion.insert(
          title: book.title,
          formatId: book.formatId,
          filePath: book.filePath,
          fileSizeBytes: book.fileSizeBytes,
          addedAt: book.addedAt,
          author: Value<String?>(book.author),
          coverPath: Value<String?>(book.coverPath),
          encoding: Value<String?>(book.encoding),
          chapterCount: Value<int>(book.chapterCount),
        ),
      );

  @override
  Future<void> markOpened(int id, DateTime at) async {
    await (_db.update(_db.books)..where((Books table) => table.id.equals(id))).write(
      BooksCompanion(lastOpenedAt: Value<DateTime>(at)),
    );
  }

  @override
  Future<void> softDelete(int id) => softDeleteMany(<int>[id]);

  @override
  Future<void> softDeleteMany(List<int> ids) async {
    if (ids.isEmpty) return;
    final DateTime now = DateTime.now().toUtc();
    await (_db.update(_db.books)..where((Books table) => table.id.isIn(ids))).write(
      BooksCompanion(deletedAt: Value<DateTime>(now)),
    );
  }

  @override
  Stream<List<Book>> watchDeleted() {
    final query = _db.select(_db.books)
      ..where((Books table) => table.deletedAt.isNotNull())
      ..orderBy(<OrderClauseGenerator<$BooksTable>>[
        (Books table) => OrderingTerm.desc(table.deletedAt),
        (Books table) => OrderingTerm.asc(table.title),
      ]);
    return query.watch().map((List<BookRow> rows) => rows.map(_toEntity).toList(growable: false));
  }

  @override
  Future<void> restore(int id) async {
    await (_db.update(_db.books)..where((Books table) => table.id.equals(id))).write(
      const BooksCompanion(deletedAt: Value<DateTime?>(null)),
    );
  }

  @override
  Future<void> purge(int id) async {
    // No `onDelete: cascade` on the foreign keys, so dependants go first and
    // the whole thing runs in one transaction: a half-deleted book would leave
    // orphans that no query would ever surface.
    await _db.transaction(() async {
      await (_db.delete(_db.annotations)..where((Annotations t) => t.bookId.equals(id))).go();
      await (_db.delete(_db.bookmarks)..where((Bookmarks t) => t.bookId.equals(id))).go();
      await (_db.delete(_db.pageLayouts)..where((PageLayouts t) => t.bookId.equals(id))).go();
      await (_db.delete(_db.progressRows)..where((ProgressRows t) => t.bookId.equals(id))).go();
      await (_db.delete(
        _db.readingSessions,
      )..where((ReadingSessions t) => t.bookId.equals(id))).go();
      await (_db.delete(_db.chapters)..where((Chapters t) => t.bookId.equals(id))).go();
      await (_db.delete(_db.books)..where((Books t) => t.id.equals(id))).go();
    });
  }

  Book _toEntity(BookRow row) => Book(
    id: row.id,
    title: row.title,
    formatId: row.formatId,
    filePath: row.filePath,
    fileSizeBytes: row.fileSizeBytes,
    addedAt: row.addedAt,
    author: row.author,
    coverPath: row.coverPath,
    encoding: row.encoding,
    chapterCount: row.chapterCount,
    lastOpenedAt: row.lastOpenedAt,
    deletedAt: row.deletedAt,
  );
}
