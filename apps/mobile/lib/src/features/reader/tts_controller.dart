import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_reader_engine/modoo_reader_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../providers/app_providers.dart';
import 'speech_engine.dart';

part 'tts_controller.g.dart';

/// The platform engine, overridable so widget tests never touch real speech.
@Riverpod(keepAlive: true)
SpeechEngine speechEngine(Ref ref) {
  final SystemSpeechEngine engine = SystemSpeechEngine();
  ref.onDispose(() => engine.dispose());
  return engine;
}

/// Where playback gets the book text and chapter table from.
///
/// An interface so controller tests can run without a database or files.
abstract interface class TtsLibrary {
  Future<String> text(int bookId);

  Future<List<Chapter>> chapters(int bookId);
}

/// Reads a book's text and chapter table through the app's providers.
@Riverpod(keepAlive: true)
TtsLibrary ttsLibrary(Ref ref) => _ProviderTtsLibrary(ref);

final class _ProviderTtsLibrary implements TtsLibrary {
  _ProviderTtsLibrary(this._ref);

  final Ref _ref;

  @override
  Future<String> text(int bookId) => _ref.read(bookTextProvider(bookId).future);

  @override
  Future<List<Chapter>> chapters(int bookId) => _ref.read(chaptersProvider(bookId).future);
}

/// What the listen sheet shows, and where the reader should scroll to.
@immutable
final class TtsState {
  const TtsState({
    this.playing = false,
    this.paused = false,
    this.loading = false,
    this.rate = 1,
    this.chapterIndex = 0,
    this.segmentStart = 0,
    this.segmentEnd = 0,
    this.title = '',
    this.segmentText = '',
    this.bookId,
    this.message,
    this.sleepUntil,
  });

  final bool playing;
  final bool paused;

  /// True while the next chapter is being loaded before speech resumes.
  final bool loading;

  /// Playback speed multiplier; 1 is the platform default.
  final double rate;

  /// Chapter being spoken. The reader uses it to jump to the right chapter when
  /// following along, which is not necessarily the one on screen.
  final int chapterIndex;

  /// Character offsets, relative to the chapter, of the sentence being spoken.
  final int segmentStart;
  final int segmentEnd;

  /// Chapter title, for the sheet header.
  final String title;

  /// Text of the sentence being spoken, so the sheet can show it even after
  /// playback has moved into a chapter the sheet never loaded.
  final String segmentText;

  /// Book owning this playback, when one has been started. A newly opened
  /// sheet compares it with its own book before deciding to start a session.
  final int? bookId;

  /// Last failure, if any. Cleared when playback restarts.
  final String? message;

  /// When a sleep timer will stop playback, if one is armed.
  ///
  /// Held in the state rather than only in a [Timer] so the sheet can show it
  /// is armed; a timer the UI cannot see would be indistinguishable from none.
  final DateTime? sleepUntil;

  TtsState copyWith({
    bool? playing,
    bool? paused,
    bool? loading,
    double? rate,
    int? chapterIndex,
    int? segmentStart,
    int? segmentEnd,
    String? title,
    String? segmentText,
    int? bookId,
    bool clearBookId = false,
    String? message,
    bool clearMessage = false,
    DateTime? sleepUntil,
    bool clearSleepUntil = false,
  }) {
    return TtsState(
      playing: playing ?? this.playing,
      paused: paused ?? this.paused,
      loading: loading ?? this.loading,
      rate: rate ?? this.rate,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      segmentStart: segmentStart ?? this.segmentStart,
      segmentEnd: segmentEnd ?? this.segmentEnd,
      title: title ?? this.title,
      segmentText: segmentText ?? this.segmentText,
      bookId: clearBookId ? null : (bookId ?? this.bookId),
      message: clearMessage ? null : (message ?? this.message),
      sleepUntil: clearSleepUntil ? null : (sleepUntil ?? this.sleepUntil),
    );
  }
}

/// Speaks a book chapter by chapter, sentence by sentence.
///
/// The controller owns chapter loading and continuation, so playback does not
/// depend on the reader screen being mounted: a chapter that ends rolls into
/// the next one even while the user is on another tab or the app is in the
/// background. Sequential utterances instead of one long `speak()` call:
/// pause/stop land at once, and every finished sentence gives the reader a new
/// offset to scroll to.
@Riverpod(keepAlive: true)
class TtsController extends _$TtsController {
  List<TtsSegment> _segments = const <TtsSegment>[];
  int _index = 0;

  /// Bumped whenever a new session or an explicit stop makes pending engine
  /// callbacks stale. Callbacks capture the generation they were bound for, so
  /// a stop racing a completion can never advance to the next sentence.
  int _generation = 0;
  String _language = '';
  String _bookText = '';
  List<Chapter> _chapters = const <Chapter>[];
  int _chapterIndex = 0;
  String _chapterText = '';
  ({int chapterIndex, String text, List<TtsSegment> segments})? _prefetch;
  Timer? _sleepTimer;

  /// Sleep timers live in memory only: a timer that survives a process restart
  /// would fire hours later, on a different page, with no way to explain why.
  Timer? get sleepTimer => _sleepTimer;

  @override
  TtsState build() {
    final SpeechEngine engine = ref.watch(speechEngineProvider);
    engine.onDone = null;
    engine.onError = null;
    ref.onDispose(() {
      _generation++;
      _clearSleepTimer();
      engine.onDone = null;
      engine.onError = null;
      unawaited(engine.stop());
    });
    return const TtsState();
  }

  /// Starts speaking a book at [chapterIndex], from a chapter-relative [from].
  Future<void> start({required int bookId, required int chapterIndex, required int from}) async {
    final int generation = ++_generation;
    final SpeechEngine engine = ref.read(speechEngineProvider);
    engine.onDone = null;
    engine.onError = null;
    try {
      await engine.stop();
    } on Object catch (error) {
      if (ref.mounted && generation == _generation) _handleError(generation, '$error');
      return;
    }
    if (!ref.mounted || generation != _generation) return;
    _clearSleepTimer();
    _prefetch = null;
    _segments = const <TtsSegment>[];
    _bookText = '';
    _chapterText = '';
    _index = 0;
    _chapterIndex = chapterIndex;
    state = state.copyWith(
      playing: false,
      paused: false,
      loading: true,
      bookId: bookId,
      chapterIndex: chapterIndex,
      title: '',
      segmentStart: 0,
      segmentEnd: 0,
      segmentText: '',
      clearMessage: true,
      clearSleepUntil: true,
    );
    try {
      final TtsLibrary library = ref.read(ttsLibraryProvider);
      final List<Chapter> chapters = await library.chapters(bookId);
      final String bookText = await library.text(bookId);
      if (!ref.mounted || generation != _generation) return;
      _chapters = chapters;
      _bookText = bookText;
      if (chapters.isEmpty) {
        state = state.copyWith(loading: false, playing: false, paused: false);
        return;
      }
      int target = chapterIndex.clamp(0, chapters.length - 1);
      int fromOffset = from;
      ({String text, List<TtsSegment> segments})? data;
      while (target < chapters.length) {
        final ({String text, List<TtsSegment> segments}) candidate = _dataFor(target);
        if (candidate.segments.isNotEmpty) {
          data = candidate;
          break;
        }
        target++;
        fromOffset = 0;
      }
      if (data == null) {
        state = state.copyWith(loading: false, playing: false, paused: false);
        return;
      }
      if (!await _ensureLanguage(data.text, generation)) return;
      try {
        await engine.setRate(state.rate);
      } on Object catch (error) {
        if (ref.mounted && generation == _generation) _handleError(generation, '$error');
        return;
      }
      if (!ref.mounted || generation != _generation) return;
      _chapterIndex = target;
      _chapterText = data.text;
      _segments = data.segments;
      _index = ttsSegmentIndexFor(_segments, fromOffset.clamp(0, _chapterText.length));
      final TtsSegment segment = _segments[_index];
      state = state.copyWith(
        playing: true,
        paused: false,
        loading: false,
        bookId: bookId,
        title: chapters[target].title,
        chapterIndex: target,
        segmentStart: segment.start,
        segmentEnd: segment.end,
        segmentText: segment.textIn(_chapterText),
        clearMessage: true,
      );
      _preparePrefetch(target + 1);
      await _speakCurrent(generation);
    } on Object catch (error) {
      if (ref.mounted && generation == _generation) _handleError(generation, '$error');
    }
  }

  Future<void> pause() async {
    if (!state.playing) return;
    _generation++;
    final SpeechEngine engine = ref.read(speechEngineProvider);
    engine.onDone = null;
    engine.onError = null;
    state = state.copyWith(playing: false, paused: true, loading: false);
    try {
      await engine.stop();
    } on Object catch (error) {
      if (ref.mounted) _handleError(_generation, '$error');
    }
  }

  Future<void> resume() async {
    if (state.playing || !state.paused || _segments.isEmpty || _bookText.isEmpty) return;
    final int generation = ++_generation;
    state = state.copyWith(playing: true, paused: false, loading: false, clearMessage: true);
    await _speakCurrent(generation);
  }

  Future<void> stop() async {
    _generation++;
    _clearSleepTimer();
    final SpeechEngine engine = ref.read(speechEngineProvider);
    engine.onDone = null;
    engine.onError = null;
    final double rate = state.rate;
    state = TtsState(rate: rate);
    try {
      await engine.stop();
    } on Object catch (_) {
      // A failed stop on a platform engine must not leave the UI believing
      // playback is still running.
    }
    if (!ref.mounted) return;
    _prefetch = null;
    _segments = const <TtsSegment>[];
    _bookText = '';
    _chapterText = '';
    _chapters = const <Chapter>[];
    _index = 0;
    _chapterIndex = 0;

    _language = '';
  }

  /// Arms a sleep timer, or disarms it when [after] is null.
  ///
  /// Listening in bed is the main use of TTS on a phone; without this the screen
  /// keeps talking after the reader falls asleep.
  void setSleepTimer(Duration? after) {
    _clearSleepTimer();
    if (after == null) {
      state = state.copyWith(clearSleepUntil: true);
      return;
    }
    final DateTime until = DateTime.now().add(after);
    _sleepTimer = Timer(after, () {
      _sleepTimer = null;
      unawaited(stop());
    });
    state = state.copyWith(sleepUntil: until);
  }

  void _clearSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
  }

  /// Updates the speed and, while speaking, restarts the current sentence so
  /// the new rate takes effect immediately instead of on the next sentence.
  Future<void> setRate(double rate) async {
    final double clamped = rate.clamp(0.5, 2.0).toDouble();
    state = state.copyWith(rate: clamped);
    final SpeechEngine engine = ref.read(speechEngineProvider);
    final int generationBeforeRate = _generation;
    try {
      await engine.setRate(clamped);
    } on Object catch (error) {
      if (ref.mounted && _generation == generationBeforeRate) _handleError(_generation, '$error');
      return;
    }
    if (!ref.mounted || _generation != generationBeforeRate) return;
    if (!state.playing) return;
    final int generation = ++_generation;
    engine.onDone = null;
    engine.onError = null;
    try {
      await engine.stop();
    } on Object catch (_) {
      // Fall through: if stopping failed there is no safe point to restart.
    }
    if (!ref.mounted || generation != _generation || !state.playing) return;
    await _speakCurrent(generation);
  }

  Future<void> skipToNextChapter() async {
    if (!state.playing && !state.paused) return;
    if (_chapters.isEmpty) return;
    await _skipToChapter(_chapterIndex + 1, 1, state.playing);
  }

  Future<void> skipToPreviousChapter() async {
    if (!state.playing && !state.paused) return;
    if (_chapters.isEmpty) return;
    await _skipToChapter(_chapterIndex > 0 ? _chapterIndex - 1 : _chapterIndex, -1, state.playing);
  }

  Future<void> _skipToChapter(int startIndex, int direction, bool wasPlaying) async {
    if (startIndex < 0 || startIndex >= _chapters.length) return;
    int target = startIndex;
    ({String text, List<TtsSegment> segments})? data;
    while (target >= 0 && target < _chapters.length) {
      final ({String text, List<TtsSegment> segments}) candidate = _dataFor(target);
      if (candidate.segments.isNotEmpty) {
        data = candidate;
        break;
      }
      target += direction;
    }
    if (data == null) return;
    final int generation = ++_generation;
    final SpeechEngine engine = ref.read(speechEngineProvider);
    engine.onDone = null;
    engine.onError = null;
    state = state.copyWith(loading: true);
    try {
      await engine.stop();
    } on Object catch (error) {
      if (ref.mounted && generation == _generation) _handleError(generation, '$error');
      return;
    }
    if (!ref.mounted || generation != _generation) return;
    if (!await _ensureLanguage(data.text, generation)) return;
    if (!ref.mounted || generation != _generation) return;
    _chapterIndex = target;
    _chapterText = data.text;
    _segments = data.segments;
    _index = 0;
    _prefetch = null;
    final TtsSegment segment = _segments[0];
    state = state.copyWith(
      playing: wasPlaying,
      paused: !wasPlaying,
      loading: false,
      chapterIndex: target,
      title: _chapters[target].title,
      segmentStart: segment.start,
      segmentEnd: segment.end,
      segmentText: segment.textIn(_chapterText),
      clearMessage: true,
    );
    _preparePrefetch(target + 1);
    if (wasPlaying) await _speakCurrent(generation);
  }

  Future<bool> _ensureLanguage(String text, int generation) async {
    final String language = ttsLanguageForText(text);
    if (language == _language) return true;
    try {
      await ref.read(speechEngineProvider).configure(language: language);
    } on Object catch (error) {
      if (ref.mounted && generation == _generation) _handleError(generation, '$error');
      return false;
    }
    if (!ref.mounted || generation != _generation) return false;
    _language = language;
    return true;
  }

  String _chapterTextFor(int index) {
    final Chapter chapter = _chapters[index];
    final int start = chapter.startOffset.clamp(0, _bookText.length);
    final int end = index + 1 < _chapters.length
        ? _chapters[index + 1].startOffset.clamp(start, _bookText.length)
        : _bookText.length;
    return _bookText.substring(start, end);
  }

  ({String text, List<TtsSegment> segments}) _dataFor(int index) {
    final ({int chapterIndex, String text, List<TtsSegment> segments})? prefetch = _prefetch;
    if (prefetch != null && prefetch.chapterIndex == index) {
      return (text: prefetch.text, segments: prefetch.segments);
    }
    final String text = _chapterTextFor(index);
    return (text: text, segments: ttsSegments(text));
  }

  void _preparePrefetch(int next) {
    if (next < 0 || next >= _chapters.length) {
      _prefetch = null;
      return;
    }
    final ({String text, List<TtsSegment> segments}) data = _dataFor(next);
    _prefetch = (chapterIndex: next, text: data.text, segments: data.segments);
  }

  Future<void> _speakCurrent(int generation) async {
    if (!ref.mounted || generation != _generation) return;
    if (_index < 0 || _index >= _segments.length) {
      state = state.copyWith(playing: false, paused: false, loading: false);
      return;
    }
    final TtsSegment segment = _segments[_index];
    final String text = segment.textIn(_chapterText);
    final SpeechEngine engine = ref.read(speechEngineProvider);
    engine.onDone = () => _handleDone(generation);
    engine.onError = (String message) => _handleError(generation, message);
    state = state.copyWith(segmentStart: segment.start, segmentEnd: segment.end, segmentText: text);
    try {
      await engine.speak(text);
    } on Object catch (error) {
      _handleError(generation, '$error');
    }
  }

  void _handleDone(int generation) {
    if (generation != _generation || !state.playing) return;
    _index++;
    if (_index >= _segments.length) {
      unawaited(_advanceChapter(generation));
      return;
    }
    unawaited(_speakCurrent(generation));
  }

  void _handleError(int generation, String message) {
    if (generation != _generation) return;
    state = state.copyWith(playing: false, paused: false, loading: false, message: message);
  }

  Future<void> _advanceChapter(int generation) async {
    if (!ref.mounted || generation != _generation || !state.playing) return;
    int target = _chapterIndex + 1;
    while (target < _chapters.length) {
      final ({String text, List<TtsSegment> segments}) data = _dataFor(target);
      if (data.segments.isNotEmpty) {
        if (!await _ensureLanguage(data.text, generation)) return;
        if (!ref.mounted || generation != _generation || !state.playing) return;
        _chapterIndex = target;
        _chapterText = data.text;
        _segments = data.segments;
        _index = 0;
        _prefetch = null;
        final TtsSegment segment = _segments[0];
        state = state.copyWith(
          chapterIndex: target,
          title: _chapters[target].title,
          segmentStart: segment.start,
          segmentEnd: segment.end,
          segmentText: segment.textIn(_chapterText),
          playing: true,
          paused: false,
          loading: false,
          clearMessage: true,
        );
        _preparePrefetch(target + 1);
        await _speakCurrent(generation);
        return;
      }
      target++;
    }
    state = state.copyWith(
      playing: false,
      paused: false,
      loading: false,
      segmentStart: 0,
      segmentEnd: 0,
      segmentText: '',
    );
  }
}
