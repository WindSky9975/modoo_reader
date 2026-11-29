import 'package:flutter_test/flutter_test.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_reader/src/features/reader/notes_markdown.dart';

void main() {
  final DateTime now = DateTime(2026, 11, 29, 18, 5);

  Annotation note({
    int chapterIndex = 0,
    String excerpt = '他站在门口。',
    String body = '这里有点突然。',
    bool highlighted = false,
  }) => Annotation(
    id: 1,
    bookId: 7,
    chapterIndex: chapterIndex,
    startOffset: 10,
    endOffset: 16,
    excerpt: excerpt,
    body: body,
    createdAt: now,
    highlighted: highlighted,
  );

  Bookmark mark({int chapterIndex = 1, String excerpt = '风从北面吹来。', String? note}) => Bookmark(
    id: 2,
    bookId: 7,
    chapterIndex: chapterIndex,
    charOffset: 3,
    excerpt: excerpt,
    note: note,
    createdAt: now,
  );

  test('groups notes and bookmarks by chapter in reading order', () {
    final String markdown = buildNotesMarkdown(
      bookTitle: '夜色与破晓',
      annotations: <Annotation>[note(excerpt: '他站在门口。', body: '这里有点突然。')],
      bookmarks: <Bookmark>[mark(chapterIndex: 1, note: '回头再看')],
      chapterTitle: (int index) => index == 0 ? '第一章 起点' : '第二章 归来',
      now: now,
    );

    expect(markdown, startsWith('# 《夜色与破晓》批注与书签'));
    expect(markdown, contains('- 导出时间：2026-11-29 18:05'));
    expect(markdown, contains('- 批注：1 条'));
    expect(markdown, contains('- 书签：1 条'));
    // Chapter 1 comes before chapter 2 even though the bookmark was added last.
    expect(markdown.indexOf('## 第一章 起点'), lessThan(markdown.indexOf('## 第二章 归来')));
    expect(markdown, contains('> 他站在门口。'));
    expect(markdown, contains('这里有点突然。'));
    expect(markdown, contains('- 书签：风从北面吹来。 — 回头再看'));
  });

  test('keeps a multi-line excerpt on one quoted line', () {
    final String markdown = buildNotesMarkdown(
      bookTitle: '书',
      annotations: <Annotation>[note(excerpt: '第一行\n第二行', body: '想法')],
      bookmarks: const <Bookmark>[],
      chapterTitle: (int index) => '',
      now: now,
    );

    expect(markdown, contains('> 第一行 / 第二行'));
    expect(markdown, isNot(contains('> 第一行\n第二行')));
  });

  test('says so when there is nothing to export', () {
    final String markdown = buildNotesMarkdown(
      bookTitle: '空书',
      annotations: const <Annotation>[],
      bookmarks: const <Bookmark>[],
      chapterTitle: (int index) => '',
      now: now,
    );

    expect(markdown, contains('这本书还没有批注或书签。'));
    expect(markdown, isNot(contains('## ')));
  });

  test('marks an underlined paragraph that has no remark', () {
    final String markdown = buildNotesMarkdown(
      bookTitle: '书',
      annotations: <Annotation>[note(body: '', highlighted: true)],
      bookmarks: const <Bookmark>[],
      chapterTitle: (int index) => '第一章',
      now: now,
    );

    expect(markdown, contains('_（仅划线）_'));
    expect(markdown, isNot(contains('_（没有写正文）_')));
  });

  test('falls back to a generated chapter heading', () {
    final String markdown = buildNotesMarkdown(
      bookTitle: '书',
      annotations: <Annotation>[note(chapterIndex: 2, body: '想法')],
      bookmarks: const <Bookmark>[],
      chapterTitle: (int index) => '',
      now: now,
    );

    expect(markdown, contains('## 第 3 章'));
  });
}
