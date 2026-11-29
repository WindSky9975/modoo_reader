/// Splitting chapter text into utterances a text-to-speech engine can speak.
///
/// A platform TTS engine is happiest with short, complete sentences: it
/// applies its own pauses at punctuation, and a ten thousand character
/// paragraph makes stop/pause feel broken. The splitter therefore breaks after
/// sentence-ending marks and never returns a piece longer than [maxLength],
/// while keeping every offset so the reader can scroll to the sentence being
/// spoken.
library;

/// Marks that end a spoken sentence in Chinese and Western typography.
const Set<String> _sentenceEnders = <String>{'。', '！', '？', '…', '；', '.', '!', '?', ';', '\n'};

/// Characters that stay glued to the preceding sentence when they follow an
/// ender: closing quotes and brackets belong to the sentence they close.
const Set<String> _trailingMarks = <String>{'”', '’', '」', '』', '）', '》', '"', "'", ')', ']'};

/// A span of [text] that should be spoken as one utterance.
final class TtsSegment {
  const TtsSegment({required this.start, required this.end});

  final int start;
  final int end;

  String textIn(String text) => text.substring(start, end);

  @override
  bool operator ==(Object other) => other is TtsSegment && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'TtsSegment($start, $end)';
}

/// Splits [text] into segments of at most [maxLength] characters.
///
/// The returned segments cover [text] in order and strip leading whitespace
/// from each one, so `segments.first.start` may be greater than zero. Empty
/// input yields an empty list, which lets the caller treat "nothing to read"
/// and "already finished" the same way.
List<TtsSegment> ttsSegments(String text, {int maxLength = 80}) {
  if (maxLength < 8) {
    throw ArgumentError.value(maxLength, 'maxLength', 'must be at least 8');
  }
  final List<TtsSegment> segments = <TtsSegment>[];
  int start = _skipSpace(text, 0);
  int index = start;
  while (index < text.length) {
    final bool atEnder = _sentenceEnders.contains(text[index]);
    if (!atEnder) {
      if (index - start >= maxLength) {
        segments.add(TtsSegment(start: start, end: index));
        start = _skipSpace(text, index);
      }
      index++;
      continue;
    }
    int end = index + 1;
    while (end < text.length && _trailingMarks.contains(text[end])) {
      end++;
    }
    segments.add(TtsSegment(start: start, end: end));
    start = _skipSpace(text, end);
    index = start;
  }
  if (start < text.length) {
    segments.add(TtsSegment(start: start, end: text.length));
  }
  return segments;
}

/// The segment containing [offset], or the last one when [offset] is past the
/// end (the reader may hold a position from a longer previous layout).
int ttsSegmentIndexFor(List<TtsSegment> segments, int offset) {
  for (int i = 0; i < segments.length; i++) {
    if (offset < segments[i].end) return i;
  }
  return segments.isEmpty ? 0 : segments.length - 1;
}

int _skipSpace(String text, int index) {
  int i = index;
  while (i < text.length && (text[i] == ' ' || text[i] == '\t' || text[i] == '\n')) {
    i++;
  }
  return i;
}
