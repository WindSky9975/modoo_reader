import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:modoo_reader_engine/modoo_reader_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'speech_engine.dart';

part 'tts_controller.g.dart';

/// The platform engine, overridable so widget tests never touch real speech.
@Riverpod(keepAlive: true)
SpeechEngine speechEngine(Ref ref) {
  final SystemSpeechEngine engine = SystemSpeechEngine();
  ref.onDispose(() => engine.dispose());
  return engine;
}

/// What the listen sheet shows, and where the reader should scroll to.
@immutable
final class TtsState {
  const TtsState({
    this.playing = false,
    this.paused = false,
    this.rate = 1,
    this.chapterIndex = 0,
    this.segmentStart = 0,
    this.segmentEnd = 0,
    this.title = '',
    this.message,
    this.sleepUntil,
  });

  final bool playing;
  final bool paused;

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
    double? rate,
    int? chapterIndex,
    int? segmentStart,
    int? segmentEnd,
    String? title,
    String? message,
    bool clearMessage = false,
    DateTime? sleepUntil,
    bool clearSleepUntil = false,
  }) {
    return TtsState(
      playing: playing ?? this.playing,
      paused: paused ?? this.paused,
      rate: rate ?? this.rate,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      segmentStart: segmentStart ?? this.segmentStart,
      segmentEnd: segmentEnd ?? this.segmentEnd,
      title: title ?? this.title,
      message: clearMessage ? null : (message ?? this.message),
      sleepUntil: clearSleepUntil ? null : (sleepUntil ?? this.sleepUntil),
    );
  }
}

/// Speaks one chapter, sentence by sentence.
///
/// Sequential utterances instead of one long `speak()` call: pause/stop land at
/// once, and every finished sentence gives the reader a new offset to scroll to.
@Riverpod(keepAlive: true)
class TtsController extends _$TtsController {
  List<TtsSegment> _segments = const <TtsSegment>[];
  String _text = '';
  int _index = 0;
  bool _configured = false;
  Timer? _sleepTimer;

  /// Sleep timers live in memory only: a timer that survives a process restart
  /// would fire hours later, on a different page, with no way to explain why.
  Timer? get sleepTimer => _sleepTimer;

  @override
  TtsState build() {
    final SpeechEngine engine = ref.watch(speechEngineProvider);
    engine.onDone = _handleDone;
    engine.onError = _handleError;
    ref.onDispose(() {
      engine.onDone = null;
      engine.onError = null;
      _clearSleepTimer();
      engine.stop();
    });
    return const TtsState();
  }

  /// Starts speaking [text] from [from] (a chapter-relative character offset).
  Future<void> start({
    required String title,
    required String text,
    required int from,
    required int chapterIndex,
  }) async {
    await _stopEngine();
    _text = text;
    _segments = ttsSegments(text);
    if (_segments.isEmpty) {
      state = const TtsState();
      return;
    }
    _index = ttsSegmentIndexFor(_segments, from.clamp(0, text.length));
    final SpeechEngine engine = ref.read(speechEngineProvider);
    if (!_configured && engine is SystemSpeechEngine) {
      await engine.configure();
      _configured = true;
    }
    await engine.setRate(state.rate);
    state = state.copyWith(
      playing: true,
      paused: false,
      title: title,
      chapterIndex: chapterIndex,
      clearMessage: true,
      segmentStart: _segments[_index].start,
      segmentEnd: _segments[_index].end,
    );
    await _speakCurrent();
  }

  Future<void> pause() async {
    if (!state.playing) return;
    await ref.read(speechEngineProvider).stop();
    // `stop()` fires the completion handler on some platforms; the index is
    // deliberately not advanced here so resume replays the same sentence.
    state = state.copyWith(paused: true, playing: false);
  }

  Future<void> resume() async {
    if (state.playing || _segments.isEmpty) return;
    state = state.copyWith(playing: true, paused: false, clearMessage: true);
    await _speakCurrent();
  }

  Future<void> stop() async {
    await _stopEngine();
    _clearSleepTimer();
    state = const TtsState();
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
      _stopEngine();
      state = const TtsState();
    });
    state = state.copyWith(sleepUntil: until);
  }

  void _clearSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
  }

  /// Speaks the next chapter when the current one ends.
  ///
  /// The reader owns chapter loading, so it hears this through [state] reaching
  /// the end with [playing] false and calls [start] again.
  Future<void> setRate(double rate) async {
    state = state.copyWith(rate: rate);
    await ref.read(speechEngineProvider).setRate(rate);
  }

  Future<void> _speakCurrent() async {
    if (_index < 0 || _index >= _segments.length) {
      state = state.copyWith(playing: false, paused: false);
      return;
    }
    final TtsSegment segment = _segments[_index];
    state = state.copyWith(segmentStart: segment.start, segmentEnd: segment.end);
    await ref.read(speechEngineProvider).speak(segment.textIn(_text));
  }

  void _handleDone() {
    if (!state.playing) return;
    _index++;
    if (_index >= _segments.length) {
      state = state.copyWith(playing: false, paused: false);
      return;
    }
    _speakCurrent();
  }

  void _handleError(String message) {
    state = state.copyWith(playing: false, paused: false, message: message);
  }

  Future<void> _stopEngine() async {
    final SpeechEngine engine = ref.read(speechEngineProvider);
    engine.onDone = null;
    await engine.stop();
    engine.onDone = _handleDone;
  }
}
