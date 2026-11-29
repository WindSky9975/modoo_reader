/// Chinese punctuation squeezing.
///
/// Full-width punctuation occupies a whole em, so a run like `，` at the end of
/// a clause leaves a visible gap. Readers in this market squeeze those glyphs to
/// half width (DEVELOPMENT_PLAN §3.5.4). We keep the glyph itself and subtract
/// half an em from its advance via `letterSpacing`: the advance shrinks, the
/// baseline and the line box do not move, so pagination stays stable.
library;

/// Full-width marks that get squeezed, in the order the plan lists them.
const Set<String> squeezablePunctuation = <String>{'，', '。', '、', '；', '：', '」', '』', '）', '》'};

/// True when [character] is a mark that may be squeezed.
bool isSqueezable(String character) => squeezablePunctuation.contains(character);

/// A run of characters sharing the same squeeze flag.
final class PunctRun {
  const PunctRun({required this.start, required this.end, required this.compressed});

  /// Inclusive start offset into the text this run was built from.
  final int start;

  /// Exclusive end offset.
  final int end;

  final bool compressed;

  @override
  bool operator ==(Object other) =>
      other is PunctRun &&
      other.start == start &&
      other.end == end &&
      other.compressed == compressed;

  @override
  int get hashCode => Object.hash(start, end, compressed);

  @override
  String toString() => 'PunctRun($start..$end, compressed: $compressed)';
}

/// Splits [text] into runs of squeezed and unsqueezed characters.
///
/// The runs always cover the whole text in order, and [PunctRun.start] /
/// [PunctRun.end] index the original string, so callers can keep character
/// offsets intact while styling spans.
List<PunctRun> squeezeRuns(String text) {
  if (text.isEmpty) return const <PunctRun>[];
  final List<PunctRun> runs = <PunctRun>[];
  int runStart = 0;
  bool runCompressed = isSqueezable(text[0]);
  for (int i = 1; i < text.length; i++) {
    final bool compressed = isSqueezable(text[i]);
    if (compressed != runCompressed) {
      runs.add(PunctRun(start: runStart, end: i, compressed: runCompressed));
      runStart = i;
      runCompressed = compressed;
    }
  }
  runs.add(PunctRun(start: runStart, end: text.length, compressed: runCompressed));
  return runs;
}
