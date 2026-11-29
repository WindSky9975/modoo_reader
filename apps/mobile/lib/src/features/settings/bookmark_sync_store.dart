import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_sync/modoo_sync.dart';

/// Maps bookmarks between the database and the sync document.
///
/// The database knows book ids; the document knows titles. Everything that
/// cannot be matched by title is skipped, which is what makes a device that
/// never imported a book simply not participate in it.
final class RepositoryBookmarkStore implements BookmarkSyncStore {
  RepositoryBookmarkStore({required this.bookmarks, required this.books});

  final BookmarkRepository bookmarks;
  final BookRepository books;

  @override
  Future<List<BookmarkEntry>> readEntries() async {
    final List<Book> shelf = await books.watchAll().first;
    final Map<int, Book> byId = <int, Book>{for (final Book book in shelf) book.id: book};
    final List<Bookmark> rows = await bookmarks.listAll();
    return <BookmarkEntry>[
      for (final Bookmark row in rows)
        if (byId[row.bookId] != null)
          BookmarkEntry(
            title: byId[row.bookId]!.title,
            chapterIndex: row.chapterIndex,
            charOffset: row.charOffset,
            excerpt: row.excerpt,
            note: row.note,
            // Bookmarks carry `createdAt` only; using it as the timestamp keeps
            // the merge honest (the newest note edit loses against a newer
            // bookmark, which is a limitation of the schema, not of the merge).
            updatedAt: row.createdAt,
          ),
    ];
  }

  @override
  Future<void> applyEntries(List<BookmarkEntry> entries) async {
    final List<Book> shelf = await books.watchAll().first;
    final Map<String, Book> byTitle = <String, Book>{
      for (final Book book in shelf) book.title: book,
    };
    for (final BookmarkEntry entry in entries) {
      final Book? book = byTitle[entry.title];
      if (book == null) continue;
      await bookmarks.add(
        Bookmark(
          id: 0,
          bookId: book.id,
          chapterIndex: entry.chapterIndex,
          charOffset: entry.charOffset,
          excerpt: entry.excerpt,
          createdAt: entry.updatedAt,
          note: entry.note,
        ),
      );
    }
  }
}
