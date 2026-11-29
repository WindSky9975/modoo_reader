import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_sync/modoo_sync.dart';

/// Maps paragraph notes between the database and the sync document.
///
/// Notes and highlights share one table, so a bare underline travels as a note
/// with an empty body and `highlighted: true`.
final class RepositoryAnnotationStore implements AnnotationSyncStore {
  RepositoryAnnotationStore({required this.annotations, required this.books});

  final AnnotationRepository annotations;
  final BookRepository books;

  @override
  Future<List<AnnotationEntry>> readEntries() async {
    final List<Book> shelf = await books.watchAll().first;
    final Map<int, Book> byId = <int, Book>{for (final Book book in shelf) book.id: book};
    final List<Annotation> rows = await annotations.listAll();
    return <AnnotationEntry>[
      for (final Annotation row in rows)
        if (byId[row.bookId] != null)
          AnnotationEntry(
            title: byId[row.bookId]!.title,
            chapterIndex: row.chapterIndex,
            startOffset: row.startOffset,
            endOffset: row.endOffset,
            excerpt: row.excerpt,
            body: row.body,
            highlighted: row.highlighted,
            // The table has `createdAt` only; see the limitation noted in the
            // bookmark store.
            updatedAt: row.createdAt,
          ),
    ];
  }

  @override
  Future<void> applyEntries(List<AnnotationEntry> entries) async {
    final List<Book> shelf = await books.watchAll().first;
    final Map<String, Book> byTitle = <String, Book>{
      for (final Book book in shelf) book.title: book,
    };
    for (final AnnotationEntry entry in entries) {
      final Book? book = byTitle[entry.title];
      if (book == null) continue;
      await annotations.add(
        Annotation(
          id: 0,
          bookId: book.id,
          chapterIndex: entry.chapterIndex,
          startOffset: entry.startOffset,
          endOffset: entry.endOffset,
          excerpt: entry.excerpt,
          body: entry.body,
          createdAt: entry.updatedAt,
          highlighted: entry.highlighted,
        ),
      );
    }
  }
}
