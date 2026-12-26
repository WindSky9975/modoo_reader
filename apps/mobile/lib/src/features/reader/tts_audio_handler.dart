import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tts_controller.dart';

/// Bridges [TtsController] to the Android media notification.
///
/// Playback itself stays in [TtsController]: the handler is only a remote
/// control surface. Keeping it that way means the reader, the sheet and the
/// notification all drive one state machine instead of three.
///
/// Limitation worth knowing: pressing play on the notification resumes a paused
/// chapter, but cannot *start* reading a chapter that was never opened — the
/// handler has no way to know which book and offset the reader is on. That
/// action stays in the app.
final class TtsAudioHandler extends BaseAudioHandler {
  TtsAudioHandler(this._container) {
    _subscription = _container.listen<TtsState>(
      ttsControllerProvider,
      (TtsState? previous, TtsState next) => _publish(next),
      fireImmediately: true,
    );
  }

  final ProviderContainer _container;
  late final ProviderSubscription<TtsState> _subscription;

  /// Last item pushed to the system, so a sentence callback does not rebuild
  /// the notification for the same chapter over and over.
  String? _mediaItemId;

  TtsController get _controller => _container.read(ttsControllerProvider.notifier);

  void _publish(TtsState state) {
    final bool hasChapter = state.title.isNotEmpty;
    final String? itemId = hasChapter ? '${state.bookId ?? 0}-chapter-${state.chapterIndex}' : null;
    if (itemId != _mediaItemId) {
      _mediaItemId = itemId;
      mediaItem.add(
        hasChapter
            ? MediaItem(id: itemId!, title: state.title, artist: 'modoo_reader', duration: null)
            : null,
      );
    }
    playbackState.add(
      PlaybackState(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          if (state.playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const <MediaAction>{
          MediaAction.skipToPrevious,
          MediaAction.skipToNext,
          MediaAction.stop,
        },
        androidCompactActionIndices: const <int>[0, 1, 2],
        processingState: hasChapter
            ? (state.loading ? AudioProcessingState.loading : AudioProcessingState.ready)
            : AudioProcessingState.idle,
        playing: state.playing,
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: state.rate,
        errorMessage: state.message,
      ),
    );
  }

  @override
  Future<void> play() async {
    final TtsState state = _container.read(ttsControllerProvider);
    if (state.paused) await _controller.resume();
  }

  @override
  Future<void> pause() => _controller.pause();

  @override
  Future<void> skipToNext() => _controller.skipToNextChapter();

  @override
  Future<void> skipToPrevious() => _controller.skipToPreviousChapter();

  @override
  Future<void> stop() async {
    await _controller.stop();
    super.stop();
  }

  Future<void> dispose() async {
    _subscription.close();
  }
}
