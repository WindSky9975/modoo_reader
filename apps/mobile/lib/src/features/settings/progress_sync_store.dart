import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_sync/modoo_sync.dart';

/// Maps the local database onto the sync documents.
///
/// The document keys books by title (ids are per device), so this class is the
/// one place that translates between the two. A title the server knows but this
/// device has not imported is skipped: there is nowhere to put the position.
final class RepositoryProgressStore implements ProgressSyncStore {
  RepositoryProgressStore({required this.progress, required this.books, required this.deviceId});

  final ProgressRepository progress;
  final BookRepository books;
  final String deviceId;

  @override
  Future<List<ProgressEntry>> readEntries() async {
    final List<Book> shelf = await books.watchAll().first;
    final Map<int, Book> byId = <int, Book>{for (final Book book in shelf) book.id: book};
    final List<ReadingProgress> rows = await progress.listAll();
    return <ProgressEntry>[
      for (final ReadingProgress row in rows)
        if (byId[row.bookId] != null)
          ProgressEntry(
            title: byId[row.bookId]!.title,
            chapterIndex: row.chapterIndex,
            charOffset: row.charOffset,
            revision: row.revision,
            updatedAt: row.updatedAt,
          ),
    ];
  }

  @override
  Future<void> applyEntries(List<ProgressEntry> entries) async {
    final List<Book> shelf = await books.watchAll().first;
    final Map<String, Book> byTitle = <String, Book>{
      for (final Book book in shelf) book.title: book,
    };
    for (final ProgressEntry entry in entries) {
      final Book? book = byTitle[entry.title];
      if (book == null) continue;
      await progress.save(
        ReadingProgress(
          bookId: book.id,
          chapterIndex: entry.chapterIndex,
          charOffset: entry.charOffset,
          updatedAt: entry.updatedAt,
          deviceId: deviceId,
          revision: entry.revision,
        ),
      );
    }
  }
}
