import 'package:modoo_reader_engine/modoo_reader_engine.dart';
import 'package:test/test.dart';

const String _book = '''
楔子

天还没亮。

第一章 山雨欲来

风从北面来，带着湿冷的气息。

第二章 入城

城门口排着长队。
''';

void main() {
  group('ChapterSplitter', () {
    const splitter = ChapterSplitter();

    test('keeps the prologue before the first heading', () {
      final chapters = splitter.split(_book);
      expect(chapters.first.title, 'Prologue');
      expect(chapters.first.startOffset, 0);
    });

    test('finds Chinese chapter headings in order', () {
      final chapters = splitter.split(_book);
      final titles = chapters.map((chapter) => chapter.title).toList();
      expect(titles, containsAllInOrder(<String>['第一章 山雨欲来', '第二章 入城']));
      expect(
        chapters.map((chapter) => chapter.index),
        List<int>.generate(chapters.length, (i) => i),
      );
    });

    test('chapters tile the text without gaps or overlap', () {
      final chapters = splitter.split(_book);
      for (var i = 0; i < chapters.length - 1; i++) {
        expect(chapters[i].endOffset, chapters[i + 1].startOffset);
      }
      expect(chapters.last.endOffset, _book.length);
      expect(chapters.first.startOffset, 0);
    });

    test('falls back to a single chapter when there is no heading', () {
      final chapters = splitter.split('only prose, no headings at all');
      expect(chapters, hasLength(1));
      expect(chapters.single.title, 'Chapter 1');
      expect(chapters.single.endOffset, 'only prose, no headings at all'.length);
    });

    test('returns nothing for empty input', () {
      expect(splitter.split(''), isEmpty);
    });

    test('ignores prose that merely mentions a chapter number', () {
      final chapters = splitter.split('他说第三章很好看，但没有换行。');
      expect(chapters, hasLength(1));
    });
  });

  group('LayoutSpec', () {
    test('hash is stable for equal specs', () {
      const a = LayoutSpec(fontSize: 20);
      const b = LayoutSpec(fontSize: 20);
      expect(a.layoutHash, b.layoutHash);
    });

    test('every layout-affecting field changes the hash', () {
      const base = LayoutSpec();
      final variants = <LayoutSpec>[
        base.copyWith(fontSize: 20),
        base.copyWith(lineHeight: 1.8),
        base.copyWith(paragraphSpacing: 0.2),
        base.copyWith(horizontalPadding: 24),
        base.copyWith(letterSpacing: 0.5),
        base.copyWith(fontFamily: 'Noto Serif CJK'),
        base.copyWith(fontVersion: 2),
        base.copyWith(flags: Flags.hangingPunctuation),
        base.copyWith(textAlign: LayoutTextAlign.justify),
        base.copyWith(flags: Flags.punctuationSqueeze),
      ];
      final hashes = <int>{base.layoutHash, ...variants.map((variant) => variant.layoutHash)};
      expect(hashes, hasLength(variants.length + 1));
    });

    test('hash fits in 32 bits so it survives a Web build', () {
      expect(const LayoutSpec().layoutHash, lessThan(1 << 32));
    });
  });

  group('searchBook', () {
    const splitter = ChapterSplitter();

    test('returns hits in reading order with chapter-relative offsets', () {
      final chapters = splitter.split(_book);
      final hits = searchBook(text: _book, chapters: chapters, query: '城');
      expect(hits, isNotEmpty);
      int previous = -1;
      for (final hit in hits) {
        final chapter = chapters[hit.chapterIndex];
        final absolute = chapter.startOffset + hit.charOffset;
        expect(_book.substring(absolute, absolute + hit.length), '城');
        expect(absolute, greaterThan(previous));
        previous = absolute;
      }
    });

    test('is case-insensitive and literal', () {
      const book = 'Chapter One\nhello world\nhello.*\n';
      final chapters = splitter.split(book);
      expect(searchBook(text: book, chapters: chapters, query: 'HELLO'), hasLength(2));
      expect(searchBook(text: book, chapters: chapters, query: 'hello.*'), hasLength(1));
    });

    test('returns nothing for a blank query', () {
      final chapters = splitter.split(_book);
      expect(searchBook(text: _book, chapters: chapters, query: '   '), isEmpty);
    });

    test('respects maxHits', () {
      final chapters = splitter.split(_book);
      final hits = searchBook(text: _book, chapters: chapters, query: '，', maxHits: 1);
      expect(hits, hasLength(1));
    });

    test('snippets replace newlines so each hit stays on one line', () {
      final chapters = splitter.split(_book);
      final hits = searchBook(text: _book, chapters: chapters, query: '风从北面来');
      expect(hits, hasLength(1));
      expect(hits.single.snippet, isNot(contains('\n')));
    });

    test('reports where the match sits inside the snippet', () {
      final chapters = splitter.split(_book);
      final hits = searchBook(text: _book, chapters: chapters, query: '风从北面来');
      final hit = hits.single;
      final start = hit.snippetMatchStart;
      expect(
        hit.snippet.substring(start, start + hit.length),
        '风从北面来',
        reason: 'the UI highlights exactly this range',
      );
    });

    test('snippet match offset survives text before the match', () {
      const book = '第一章 起点\n\n\n城里的灯亮了。\n';
      final chapters = splitter.split(book);
      final hits = searchBook(text: book, chapters: chapters, query: '城里的灯');
      final hit = hits.single;
      expect(
        hit.snippetMatchStart,
        hit.snippet.indexOf('城里的灯'),
        reason: 'the offset must count the text the snippet kept in front',
      );
      expect(
        hit.snippet.substring(hit.snippetMatchStart, hit.snippetMatchStart + hit.length),
        '城里的灯',
      );
    });
  });

  group('pinchFontSize', () {
    test('spreading the fingers grows the text', () {
      expect(pinchFontSize(startSize: 18, startSpan: 100, span: 200), 30);
    });

    test('pinching in shrinks the text and stops at the floor', () {
      expect(pinchFontSize(startSize: 18, startSpan: 100, span: 50), 14);
    });

    test('rounds to whole points to avoid re-paginating every frame', () {
      expect(pinchFontSize(startSize: 18, startSpan: 100, span: 110), 20);
      expect(pinchFontSize(startSize: 18, startSpan: 100, span: 101), 18);
    });

    test('stays at the start size for a degenerate span', () {
      expect(pinchFontSize(startSize: 18, startSpan: 0, span: 120), 18);
      expect(pinchFontSize(startSize: 18, startSpan: 100, span: 0), 18);
    });
  });

  group('squeezeRuns', () {
    test('marks full-width closing marks and covers the whole text', () {
      final List<PunctRun> runs = squeezeRuns('你好，世界。');

      expect(runs, <PunctRun>[
        const PunctRun(start: 0, end: 2, compressed: false),
        const PunctRun(start: 2, end: 3, compressed: true),
        const PunctRun(start: 3, end: 5, compressed: false),
        const PunctRun(start: 5, end: 6, compressed: true),
      ]);
      // Offsets index the original string, so callers can style without
      // rebuilding it.
      expect(runs.first.start, 0);
      expect(runs.last.end, '你好，世界。'.length);
    });

    test('keeps adjacent marks in one run and leaves opening marks alone', () {
      // Only closing marks are squeezed: an opening 「 must keep its full
      // advance, otherwise the line would start with a half-width indent.
      expect(squeezeRuns('「引号」？'), <PunctRun>[
        const PunctRun(start: 0, end: 3, compressed: false),
        const PunctRun(start: 3, end: 4, compressed: true),
        const PunctRun(start: 4, end: 5, compressed: false),
      ]);
    });

    test('returns a single run for text without marks, and nothing for empty', () {
      expect(squeezeRuns('plain 中文'), <PunctRun>[
        const PunctRun(start: 0, end: 8, compressed: false),
      ]);
      expect(squeezeRuns(''), isEmpty);
    });
  });

  group('ttsSegments', () {
    test('splits after sentence ends and keeps every offset usable', () {
      const String text = '第一句。第二句！第三句？';
      final List<TtsSegment> segments = ttsSegments(text);

      expect(segments, <TtsSegment>[
        const TtsSegment(start: 0, end: 4),
        const TtsSegment(start: 4, end: 8),
        const TtsSegment(start: 8, end: 12),
      ]);
      for (final TtsSegment segment in segments) {
        expect(segment.textIn(text), isNotEmpty);
      }
    });

    test('keeps closing quotes with the sentence they close', () {
      const String text = '他说：“你好。”然后走了。';
      final List<TtsSegment> segments = ttsSegments(text);

      expect(segments.first.textIn(text), '他说：“你好。”');
      expect(segments.last.textIn(text), '然后走了。');
    });

    test('hard splits a paragraph with no punctuation', () {
      final String text = '甲' * 200;
      final List<TtsSegment> segments = ttsSegments(text);

      expect(segments.length, 3);
      expect(segments.first.end - segments.first.start, 80);
      expect(segments.last.end, text.length);
      expect(ttsSegments(''), isEmpty);
    });

    test('prefers a clause break in the second half of a long sentence', () {
      final String text = '${'甲' * 50}，${'乙' * 50}';
      final List<TtsSegment> segments = ttsSegments(text);

      expect(segments.first.end, 51);
      expect(segments.first.textIn(text), endsWith('，'));
      expect(segments.last.end, text.length);
    });

    test('never splits a surrogate pair at a hard cut', () {
      final String text = '${'甲' * 79}😀${'乙' * 20}';
      final List<TtsSegment> segments = ttsSegments(text);

      expect(segments.first.end, 79);
      expect(
        segments.every((TtsSegment segment) => segment.start != 80 && segment.end != 80),
        isTrue,
      );
      expect(segments.map((TtsSegment s) => s.textIn(text)).join(), text);
    });

    test('chooses the voice language from the script of the text', () {
      expect(ttsLanguageForText(''), 'zh-CN');
      expect(ttsLanguageForText('第一章 中文内容很多 with abc'), 'zh-CN');
      expect(ttsLanguageForText('Hello world, this is English.'), 'en-US');
    });

    test('finds the segment holding an offset, clamping past the end', () {
      const String text = '一二三。四五六。';
      final List<TtsSegment> segments = ttsSegments(text);

      expect(ttsSegmentIndexFor(segments, 0), 0);
      expect(ttsSegmentIndexFor(segments, 5), 1);
      expect(ttsSegmentIndexFor(segments, 999), 1);
      expect(ttsSegmentIndexFor(const <TtsSegment>[], 3), 0);
    });
  });

  group('bookProgress', () {
    test('an empty book has no progress', () {
      expect(bookProgress(absoluteOffset: 0, bookLength: 0), 0);
      expect(bookProgress(absoluteOffset: 10, bookLength: 0), 0);
    });

    test('the first character is zero and the last is one', () {
      expect(bookProgress(absoluteOffset: 0, bookLength: 200), 0);
      expect(bookProgress(absoluteOffset: 1, bookLength: 200), 0.005);
      expect(bookProgress(absoluteOffset: 200, bookLength: 200), 1);
    });

    test('reading further moves the bar by that page share', () {
      // Page starts of a four page book: 0%, 25%, 50%, 100%.
      expect(bookProgress(absoluteOffset: 0, bookLength: 100), 0);
      expect(bookProgress(absoluteOffset: 25, bookLength: 100), 0.25);
      expect(bookProgress(absoluteOffset: 50, bookLength: 100), 0.5);
      expect(bookProgress(absoluteOffset: 100, bookLength: 100), 1);
    });

    test('the end of a short last chapter still reads 100%', () {
      // The bug this replaces: a one page chapter divided by its page count,
      // so the last chapter of a two chapter book stopped at 50%.
      expect(bookProgress(absoluteOffset: 40, bookLength: 40), 1);
    });

    test('offsets outside the book are clamped', () {
      expect(bookProgress(absoluteOffset: -5, bookLength: 100), 0);
      expect(bookProgress(absoluteOffset: 500, bookLength: 100), 1);
    });
  });
}
