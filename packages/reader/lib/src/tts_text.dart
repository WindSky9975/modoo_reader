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

/// Marks that make a better break point than cutting a sentence in half when
/// it is longer than the engine's preferred utterance length.
const Set<String> _clauseBreakers = <String>{'，', '、', '：', '；', ',', ':', ';', ' ', '\t'};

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
    if (atEnder && index - start < maxLength) {
      int end = index + 1;
      while (end < text.length && _trailingMarks.contains(text[end])) {
        end++;
      }
      // Keep the ender, but never let glued closing marks push the segment
      // over the engine limit.
      final int cap = start + maxLength;
      if (end > cap) end = cap;
      segments.add(TtsSegment(start: start, end: end));
      start = _skipSpace(text, end);
      index = start;
      continue;
    }
    if (index - start >= maxLength) {
      // Leave the final character for an ender that sits just past the limit,
      // so the next segment is a short "字。" rather than a lone punctuation
      // mark. Otherwise prefer a clause break in the second half, and fall
      // back to a hard cut.
      final int limit = atEnder && index > start ? index - 1 : index;
      final int hardEnd = _preferredBreak(text, start, limit, maxLength) ?? limit;
      final int end = _safeEnd(text, start, hardEnd);
      segments.add(TtsSegment(start: start, end: end));
      start = _skipSpace(text, end);
      index = start;
      continue;
    }
    index++;
  }
  if (start < text.length) {
    segments.add(TtsSegment(start: start, end: text.length));
  }
  return segments;
}

/// Best clause boundary inside the last [maxLength] ~/ 2 characters.
int? _preferredBreak(String text, int start, int limit, int maxLength) {
  final int floor = start + maxLength ~/ 2;
  for (int i = limit - 1; i >= floor && i >= start; i--) {
    final String ch = text[i];
    if (!_clauseBreakers.contains(ch)) continue;
    final int end = ch == ' ' || ch == '\t' ? i : i + 1;
    if (end > start) return end;
  }
  return null;
}

/// Clamps [end] to the text and never splits a UTF-16 surrogate pair.
int _safeEnd(String text, int start, int end) {
  if (end < start) end = start;
  if (end > text.length) end = text.length;
  if (end > start && end < text.length) {
    final int unit = text.codeUnitAt(end - 1);
    final int next = text.codeUnitAt(end);
    if (unit >= 0xD800 && unit <= 0xDBFF && next >= 0xDC00 && next <= 0xDFFF) {
      end--;
    }
  }
  if (end <= start && start < text.length) {
    end = start + 1;
    if (end < text.length) {
      final int unit = text.codeUnitAt(start);
      final int next = text.codeUnitAt(end);
      if (unit >= 0xD800 && unit <= 0xDBFF && next >= 0xDC00 && next <= 0xDFFF) {
        end++;
      }
    }
  }
  return end;
}

/// Language tag to hand to the platform speech engine.
///
/// The first few hundred non-space characters decide by script; mixed text
/// with at least 20% CJK is read as Chinese, which keeps a Chinese novel with
/// occasional English names on the Chinese voice instead of switching voices
/// sentence by sentence.
String ttsLanguageForText(String text) {
  int counted = 0;
  int cjk = 0;
  for (final int rune in text.runes) {
    if (_isSpaceOrControl(rune)) continue;
    if (counted >= 200) break;
    counted++;
    if ((rune >= 0x4E00 && rune <= 0x9FFF) ||
        (rune >= 0x3400 && rune <= 0x4DBF) ||
        (rune >= 0xF900 && rune <= 0xFAFF) ||
        (rune >= 0x20000 && rune <= 0x2A6DF)) {
      cjk++;
    }
  }
  if (counted == 0) return 'zh-CN';
  return cjk / counted >= 0.2 ? 'zh-CN' : 'en-US';
}

bool _isSpaceOrControl(int rune) =>
    rune <= 0x20 || rune == 0xA0 || rune == 0x3000 || (rune >= 0x7F && rune <= 0x9F);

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
  while (i < text.length && _isSpaceOrControl(text.codeUnitAt(i))) {
    i++;
  }
  return i;
}
