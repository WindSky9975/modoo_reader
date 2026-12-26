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

/// Reads a book's text and chapter table through the app's providers.

@ProviderFor(ttsLibrary)
final ttsLibraryProvider = TtsLibraryProvider._();

/// Reads a book's text and chapter table through the app's providers.

final class TtsLibraryProvider extends $FunctionalProvider<TtsLibrary, TtsLibrary, TtsLibrary>
    with $Provider<TtsLibrary> {
  /// Reads a book's text and chapter table through the app's providers.
  TtsLibraryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ttsLibraryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ttsLibraryHash();

  @$internal
  @override
  $ProviderElement<TtsLibrary> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TtsLibrary create(Ref ref) {
    return ttsLibrary(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TtsLibrary value) {
    return $ProviderOverride(origin: this, providerOverride: $SyncValueProvider<TtsLibrary>(value));
  }
}

String _$ttsLibraryHash() => r'042249c7f98a2abaa66dce6f0d546adbd32cf705';

/// Speaks a book chapter by chapter, sentence by sentence.
///
/// The controller owns chapter loading and continuation, so playback does not
/// depend on the reader screen being mounted: a chapter that ends rolls into
/// the next one even while the user is on another tab or the app is in the
/// background. Sequential utterances instead of one long `speak()` call:
/// pause/stop land at once, and every finished sentence gives the reader a new
/// offset to scroll to.

@ProviderFor(TtsController)
final ttsControllerProvider = TtsControllerProvider._();

/// Speaks a book chapter by chapter, sentence by sentence.
///
/// The controller owns chapter loading and continuation, so playback does not
/// depend on the reader screen being mounted: a chapter that ends rolls into
/// the next one even while the user is on another tab or the app is in the
/// background. Sequential utterances instead of one long `speak()` call:
/// pause/stop land at once, and every finished sentence gives the reader a new
/// offset to scroll to.
final class TtsControllerProvider extends $NotifierProvider<TtsController, TtsState> {
  /// Speaks a book chapter by chapter, sentence by sentence.
  ///
  /// The controller owns chapter loading and continuation, so playback does not
  /// depend on the reader screen being mounted: a chapter that ends rolls into
  /// the next one even while the user is on another tab or the app is in the
  /// background. Sequential utterances instead of one long `speak()` call:
  /// pause/stop land at once, and every finished sentence gives the reader a new
  /// offset to scroll to.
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

String _$ttsControllerHash() => r'170e73e8d89ac74194411cdb3eb26119900a7d90';

/// Speaks a book chapter by chapter, sentence by sentence.
///
/// The controller owns chapter loading and continuation, so playback does not
/// depend on the reader screen being mounted: a chapter that ends rolls into
/// the next one even while the user is on another tab or the app is in the
/// background. Sequential utterances instead of one long `speak()` call:
/// pause/stop land at once, and every finished sentence gives the reader a new
/// offset to scroll to.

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
