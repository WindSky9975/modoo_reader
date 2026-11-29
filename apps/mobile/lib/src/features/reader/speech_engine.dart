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

  Future<void> setRate(double rate);

  Future<void> speak(String text);

  Future<void> stop();

  Future<void> dispose();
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

  /// Prepares the platform engine. Called once before the first utterance;
  /// failure to find a Chinese voice is reported rather than swallowed.
  Future<void> configure() async {
    _tts.setCompletionHandler(() => _onDone?.call());
    _tts.setCancelHandler(() => _onDone?.call());
    _tts.setErrorHandler((Object? message) => _onError?.call('$message'));
    await _tts.awaitSpeakCompletion(true);
    await _tts.setLanguage('zh-CN');
  }

  @override
  Future<void> setRate(double rate) async {
    // The platform expects 0.0-1.0; the reader offers 0.5-2.0 multipliers.
    await _tts.setSpeechRate(rate.clamp(0.2, 1.0));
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
