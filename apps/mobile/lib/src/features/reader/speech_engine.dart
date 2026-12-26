import 'package:flutter_tts/flutter_tts.dart';

/// The slice of a text-to-speech engine the reader needs.
///
/// A narrow interface keeps the playback logic testable: widget tests swap in a
/// fake, and a future plugin-provided engine (the `TtsEngine` capability) can
/// be dropped in without touching the reader.
abstract interface class SpeechEngine {
  /// Called when the current utterance finished on its own.
  set onDone(void Function()? handler);

  /// Called when the platform refused or failed an utterance.
  set onError(void Function(String message)? handler);

  /// Prepares the engine for [language] and the handlers the controller uses.
  Future<void> configure({required String language});

  /// [multiplier] is a reader-facing speed multiplier where 1.0 is normal.
  Future<void> setRate(double multiplier);

  Future<void> speak(String text);

  Future<void> stop();

  Future<void> dispose();
}

/// Maps the reader's 0.5–2.0 multiplier to the platform's 0.0–1.0 rate.
///
/// `flutter_tts` documents 0.5 as normal on Android/iOS, and the Android
/// plugin historically doubled the value to keep the default audible; the
/// earlier clamp at 1.0 made the maximum 2× and hid the top half of the
/// slider.
double flutterTtsRate(double multiplier) {
  final double value = multiplier / 2;
  return value.clamp(0.0, 1.0).toDouble();
}

/// Text-to-speech backed by the platform engine (Android TTS, iOS AVSpeech).
final class SystemSpeechEngine implements SpeechEngine {
  SystemSpeechEngine() : _tts = FlutterTts();

  final FlutterTts _tts;
  void Function()? _onDone;
  void Function(String message)? _onError;

  @override
  set onDone(void Function()? handler) => _onDone = handler;

  @override
  set onError(void Function(String message)? handler) => _onError = handler;

  /// Prepares the platform engine for the script of the text being read.
  ///
  /// The cancel handler is intentionally empty: a stop is an explicit request
  /// from the controller, and treating it as natural completion used to make a
  /// paused chapter roll straight into the next sentence (or chapter).
  @override
  Future<void> configure({required String language}) async {
    _tts.setCompletionHandler(() => _onDone?.call());
    _tts.setCancelHandler(() {});
    _tts.setErrorHandler((Object? message) => _onError?.call('$message'));
    await _tts.awaitSpeakCompletion(false);
    final Object? result = await _tts.setLanguage(language);
    if (result == 0 || result == false) {
      throw StateError('No speech voice available for $language');
    }
  }

  @override
  Future<void> setRate(double multiplier) async {
    await _tts.setSpeechRate(flutterTtsRate(multiplier));
  }

  @override
  Future<void> speak(String text) async {
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }

  @override
  Future<void> dispose() async {
    _tts.setCompletionHandler(() {});
    _tts.setCancelHandler(() {});
    _tts.setErrorHandler((Object? _) {});
    await _tts.stop();
  }
}
