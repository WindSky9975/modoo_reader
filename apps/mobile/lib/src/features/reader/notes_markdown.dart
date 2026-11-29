import 'package:modoo_domain/modoo_domain.dart';

/// Turns a book's notes and bookmarks into a Markdown document.
///
/// The document is grouped by chapter and ordered the way the reader ordered
/// the rows, so exporting never reorders what the user wrote. Everything here
/// is pure: no file I/O, no Flutter, so the format can be tested on its own.
String buildNotesMarkdown({
  required String bookTitle,
  required List<Annotation> annotations,
  required List<Bookmark> bookmarks,
  required String Function(int chapterIndex) chapterTitle,
  DateTime? now,
}) {
  final DateTime exportedAt = (now ?? DateTime.now()).toLocal();
  final StringBuffer out = StringBuffer()
    ..writeln('# 《$bookTitle》批注与书签')
    ..writeln()
    ..writeln('- 导出时间：${_timestamp(exportedAt)}')
    ..writeln('- 批注：${annotations.length} 条')
    ..writeln('- 书签：${bookmarks.length} 条')
    ..writeln();

  // Chapter index -> everything written about that chapter, in insertion order
  // (annotations first, then bookmarks), so the output mirrors the app lists.
  final List<int> chapters = <int>{
    ...annotations.map((Annotation note) => note.chapterIndex),
    ...bookmarks.map((Bookmark mark) => mark.chapterIndex),
  }.toList()..sort();

  if (chapters.isEmpty) {
    out
      ..writeln('这本书还没有批注或书签。')
      ..writeln();
    return out.toString();
  }

  for (final int chapterIndex in chapters) {
    final String title = chapterTitle(chapterIndex);
    out
      ..writeln('## ${title.isEmpty ? '第 ${chapterIndex + 1} 章' : title}')
      ..writeln();

    for (final Annotation note in annotations) {
      if (note.chapterIndex != chapterIndex) continue;
      out
        ..writeln('> ${_quote(note.excerpt)}')
        ..writeln()
        ..writeln(_prose(note))
        ..writeln();
    }

    for (final Bookmark mark in bookmarks) {
      if (mark.chapterIndex != chapterIndex) continue;
      final String note = mark.note?.trim() ?? '';
      out.writeln('- 书签：${_quote(mark.excerpt)}${note.isEmpty ? '' : ' — $note'}');
    }

    out.writeln();
  }

  return out.toString();
}

/// One line per paragraph, because a block quote with raw newlines would break
/// the quote in half.
String _quote(String text) => text
    .split('\n')
    .map((String line) => line.trim())
    .where((String line) => line.isNotEmpty)
    .join(' / ');

/// What stands in for a remark that was never written.
///
/// An underlined paragraph with no remark says so, instead of claiming the
/// reader forgot to write something.
String _prose(Annotation note) {
  final String text = note.body.trim();
  if (text.isNotEmpty) return text;
  return note.highlighted ? '_（仅划线）_' : '_（没有写正文）_';
}

String _timestamp(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}';
}
