// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tts_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The platform engine, overridable so widget tests never touch real speech.

@ProviderFor(speechEngine)
final speechEngineProvider = SpeechEngineProvider._();

/// The platform engine, overridable so widget tests never touch real speech.

final class SpeechEngineProvider
    extends $FunctionalProvider<SpeechEngine, SpeechEngine, SpeechEngine>
    with $Provider<SpeechEngine> {
  /// The platform engine, overridable so widget tests never touch real speech.
  SpeechEngineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'speechEngineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$speechEngineHash();

  @$internal
  @override
  $ProviderElement<SpeechEngine> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SpeechEngine create(Ref ref) {
    return speechEngine(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SpeechEngine value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SpeechEngine>(value),
    );
  }
}

String _$speechEngineHash() => r'18e4cc3a171db3132568ca58f449c1355854ed25';

/// Speaks one chapter, sentence by sentence.
///
/// Sequential utterances instead of one long `speak()` call: pause/stop land at
/// once, and every finished sentence gives the reader a new offset to scroll to.

@ProviderFor(TtsController)
final ttsControllerProvider = TtsControllerProvider._();

/// Speaks one chapter, sentence by sentence.
///
/// Sequential utterances instead of one long `speak()` call: pause/stop land at
/// once, and every finished sentence gives the reader a new offset to scroll to.
final class TtsControllerProvider extends $NotifierProvider<TtsController, TtsState> {
  /// Speaks one chapter, sentence by sentence.
  ///
  /// Sequential utterances instead of one long `speak()` call: pause/stop land at
  /// once, and every finished sentence gives the reader a new offset to scroll to.
  TtsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ttsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ttsControllerHash();

  @$internal
  @override
  TtsController create() => TtsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TtsState value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<TtsState>(value));
  }
}

String _$ttsControllerHash() => r'27898c8e946429705a310ad128a04d0113ff4e37';

/// Speaks one chapter, sentence by sentence.
///
/// Sequential utterances instead of one long `speak()` call: pause/stop land at
/// once, and every finished sentence gives the reader a new offset to scroll to.

abstract class _$TtsController extends $Notifier<TtsState> {
  TtsState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TtsState, TtsState>;
    final element =
        ref.element
            as $ClassProviderElement<AnyNotifier<TtsState, TtsState>, TtsState, Object?, Object?>;
    return element.handleCreate(ref, build);
  }
}
