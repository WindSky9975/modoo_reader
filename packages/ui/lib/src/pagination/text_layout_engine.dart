import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:modoo_reader_engine/modoo_reader_engine.dart';

/// The style every page of a [LayoutSpec] is measured and drawn with.
///
/// Both the paginator and the reader page call this, so a page break can never
/// disagree with the glyphs the user sees: one source of truth for family,
/// size, leading and letter spacing.
TextStyle readerTextStyle(LayoutSpec spec) => TextStyle(
  fontFamily: spec.fontFamily,
  fontSize: spec.fontSize,
  height: spec.lineHeight,
  letterSpacing: spec.letterSpacing,
);

/// The style for a chapter heading drawn at the top of the first page.
///
/// Derived from [spec] rather than from the theme so that changing font size
/// also invalidates the cached page table (the heading height changes too).
TextStyle readerHeadingStyle(LayoutSpec spec) => TextStyle(
  fontFamily: spec.fontFamily,
  fontSize: spec.fontSize * 1.35,
  fontWeight: FontWeight.w600,
  height: 1.4,
);

/// Vertical gap below the chapter heading, in logical pixels.
double readerHeadingGap(LayoutSpec spec) => spec.fontSize * 0.9;

/// Height reserved for the chapter heading plus its gap.
///
/// The reader passes this to [PaginationRequest.firstPageInset] and draws the
/// heading with [readerHeadingStyle], so the measured inset and the drawn
/// heading agree.
double readerHeadingHeight(String title, LayoutSpec spec, double width) {
  final String heading = title.trim();
  if (heading.isEmpty || width <= 0) return 0;
  final TextPainter painter = TextPainter(
    text: TextSpan(text: heading, style: readerHeadingStyle(spec)),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
    maxLines: 2,
    ellipsis: '…',
  );
  try {
    painter.layout(maxWidth: width);
    return painter.height + readerHeadingGap(spec);
  } finally {
    painter.dispose();
  }
}

/// The style for a squeezed punctuation mark.
///
/// Same family, size and leading as [readerTextStyle], but the advance shrinks
/// by half an em through `letterSpacing`. We deliberately do not reduce
/// `fontSize`: a smaller size would shrink the line box, so a page full of
/// commas would paginate differently from the same text without them.
TextStyle readerSqueezedStyle(LayoutSpec spec) =>
    readerTextStyle(spec).copyWith(letterSpacing: spec.letterSpacing - spec.fontSize * 0.5);

/// Whether [spec] asks for punctuation squeezing (DEVELOPMENT_PLAN §3.5.4).
bool specSqueezesPunctuation(LayoutSpec spec) => spec.flags & Flags.punctuationSqueeze != 0;

/// Builds the span tree for [text] under [spec].
///
/// This is the only place squeezing happens: the paginator measures exactly
/// this tree and the reader draws it, so measure and draw cannot disagree about
/// where a line ends.
TextSpan readerTextSpan(LayoutSpec spec, String text, {TextStyle? style}) {
  final TextStyle base = style ?? readerTextStyle(spec);
  if (!specSqueezesPunctuation(spec) || text.isEmpty) {
    return TextSpan(text: text, style: base);
  }
  final TextStyle squeezed = base.copyWith(
    letterSpacing: (base.letterSpacing ?? 0) - spec.fontSize * 0.5,
  );
  return TextSpan(
    style: base,
    children: <InlineSpan>[
      for (final PunctRun run in squeezeRuns(text))
        TextSpan(text: text.substring(run.start, run.end), style: run.compressed ? squeezed : null),
    ],
  );
}

/// Maps [LayoutSpec.textAlign] onto the Flutter alignment used for drawing.
TextAlign readerTextAlign(LayoutSpec spec) => switch (spec.textAlign) {
  LayoutTextAlign.start => TextAlign.start,
  LayoutTextAlign.justify => TextAlign.justify,
};

/// Measures a chapter with `TextPainter` and cuts it into pages.
///
/// Why here and not in `packages/reader`: `TextPainter.layout` needs the UI
/// isolate's font environment, so the engine cannot run in a background
/// isolate (DEVELOPMENT_PLAN §3.5.3). The contract stays in the reader package
/// so callers never import Flutter for pagination.
///
/// The algorithm is deliberately line based:
/// 1. lay the whole chapter out once at the content width,
/// 2. ask `getPositionForOffset` for the first character of every line,
/// 3. greedily fill pages until the next line would overflow.
///
/// Pages are therefore always cut on a line boundary, which keeps a page's
/// start offset renderable with any later `LayoutSpec` whose `layoutHash`
/// differs: a cache miss re-runs this method, never re-interprets old pages.
final class TextPainterLayoutEngine implements TextLayoutEngine {
  const TextPainterLayoutEngine();

  @override
  Future<List<PageSpan>> paginate(PaginationRequest request) async {
    final String text = request.text;
    if (request.pageWidth <= 0 || request.pageHeight <= 0) {
      return const <PageSpan>[];
    }
    // A chapter can have no text at all: covers, image-only pages and broken
    // spine entries. It still needs one page, otherwise the reader has nothing
    // to show and reports "no pages" forever.
    if (text.isEmpty) {
      return const <PageSpan>[PageSpan(startOffset: 0, endOffset: 0)];
    }

    final LayoutSpec spec = request.spec;

    final TextPainter painter = TextPainter(
      text: readerTextSpan(spec, text),
      textDirection: TextDirection.ltr,
      textAlign: readerTextAlign(spec),
    );
    try {
      painter.layout(maxWidth: request.pageWidth);
      final List<LineMetrics> lines = painter.computeLineMetrics();
      if (lines.isEmpty) {
        return <PageSpan>[PageSpan(startOffset: 0, endOffset: text.length)];
      }

      final double paragraphGap = spec.paragraphSpacing * spec.fontSize;
      final List<int> lineStarts = <int>[];
      final List<double> lineHeights = <double>[];
      double top = 0;
      for (final LineMetrics line in lines) {
        final int offset = painter.getPositionForOffset(Offset(0, top + line.height / 2)).offset;
        top += line.height;
        // The cursor can sit exactly at the end of the text, and two lines can
        // report the same start (trailing spaces, empty lines); neither is a
        // line, and keeping them would produce a zero-width page.
        if (offset >= text.length) continue;
        if (lineStarts.isNotEmpty && offset <= lineStarts.last) continue;
        lineStarts.add(offset);
        lineHeights.add(line.height);
      }
      if (lineStarts.isEmpty) {
        return <PageSpan>[PageSpan(startOffset: 0, endOffset: text.length)];
      }
      // The first line always starts at 0 even if the text opens with spaces.
      lineStarts[0] = 0;

      final List<PageSpan> pages = <PageSpan>[];
      final List<double> needs = <double>[];
      for (int i = 0; i < lineStarts.length; i++) {
        final bool endsParagraph =
            i + 1 < lineStarts.length && _endsParagraph(text, lineStarts[i], lineStarts[i + 1]);
        needs.add(lineHeights[i] + (endsParagraph ? paragraphGap : 0));
      }

      int pageStart = 0;
      double used = needs.first;
      // The first page reserves room for the chapter heading. A heading taller
      // than the page still leaves the first line on that page instead of
      // producing an empty first page.
      double limit = math.max(request.pageHeight - request.firstPageInset, needs.first);
      for (int i = 1; i < lineStarts.length; i++) {
        if (used + needs[i] <= limit) {
          used += needs[i];
          continue;
        }
        // Kinsoku: a page must not open with a closing mark, so when the natural
        // break would do that, hand the last line back to the next page.
        int breakAt = i;
        while (breakAt > pageStart + 1 && _startsForbidden(text, lineStarts[breakAt])) {
          breakAt--;
        }
        pages.add(PageSpan(startOffset: lineStarts[pageStart], endOffset: lineStarts[breakAt]));
        pageStart = breakAt;
        used = 0;
        for (int k = breakAt; k <= i; k++) {
          used += needs[k];
        }
        limit = request.pageHeight;
      }
      pages.add(PageSpan(startOffset: lineStarts[pageStart], endOffset: text.length));
      return pages;
    } finally {
      painter.dispose();
    }
  }

  /// Characters that may not open a line (避头点): they close a phrase, so they
  /// belong to the line before.
  static const Set<String> lineStartForbidden = <String>{
    '，',
    '。',
    '、',
    '；',
    '：',
    '？',
    '！',
    '）',
    '」',
    '』',
    '》',
    '〉',
    '〕',
    '】',
    '·',
    '…',
    ',',
    '.',
    ';',
    ':',
    '?',
    '!',
    ')',
    ']',
    '}',
  };

  static bool _startsForbidden(String text, int offset) {
    if (offset <= 0 || offset >= text.length) return false;
    return lineStartForbidden.contains(text[offset]);
  }

  /// True when the line's last character is a newline, i.e. a paragraph ends.
  static bool _endsParagraph(String text, int start, int nextStart) {
    if (nextStart <= start) return false;
    final int last = nextStart - 1;
    return last < text.length && text.codeUnitAt(last) == 0x0A;
  }
}
