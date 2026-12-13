import 'dart:async';

import 'package:modoo_plugin_api/modoo_plugin_api.dart';

/// A [TtsEngine] that speaks nothing and reports what it would have spoken.
///
/// It exists to pin down the contract: "speak one utterance, emit exactly one
/// `started` then one `completed`, and let `stop()` cancel the rest". A real
/// engine wraps a platform voice; this one lets the host be tested without
/// audio hardware, and shows plugin authors the smallest legal implementation.
///
/// It deliberately never emits `TtsFailed` for normal use — but it does emit it
/// for an empty utterance, because a host that queues blank text should learn
/// about it from the engine rather than from silence.
final class SilentTtsEngine implements TtsEngine {
  SilentTtsEngine({this.settle = const Duration(milliseconds: 40)});

  /// How long one utterance "takes" before [TtsCompleted]. Tests shorten it.
  final Duration settle;

  final StreamController<TtsEvent> _events = StreamController<TtsEvent>.broadcast();
  final List<Utterance> _spoken = <Utterance>[];
  Timer? _timer;
  bool _stopped = false;
  bool _disposed = false;

  /// Every utterance this engine accepted, in order. Not part of the contract;
  /// useful in tests and in the plugin's own sample.
  List<Utterance> get spoken => List<Utterance>.unmodifiable(_spoken);

  @override
  String get engineId => 'modoo.example.tts';

  @override
  Stream<TtsEvent> get events => _events.stream;

  @override
  Future<bool> isAvailable(String language) async => language.trim().isNotEmpty;

  @override
  Future<void> speak(Utterance utterance) async {
    if (_disposed) return;
    if (utterance.text.trim().isEmpty) {
      _events.add(const TtsFailed('utterance is empty'));
      return;
    }
    _stopped = false;
    _spoken.add(utterance);
    _events.add(TtsStarted(utterance));
    _timer?.cancel();
    _timer = Timer(settle, () {
      if (!_stopped && !_disposed) _events.add(const TtsCompleted());
    });
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _stopped = true;
  }

  Future<void> dispose() async {
    _disposed = true;
    _timer?.cancel();
    await _events.close();
  }
}

/// Registers [SilentTtsEngine] as the app's [TtsEngine].
final class ExampleTtsPlugin implements ModooPlugin {
  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'modoo.example.tts',
    name: 'Example TTS',
    version: '0.1.0',
    sdkConstraint: ModooPluginApi.versionRange,
    capabilities: <Type>{TtsEngine},
    settings: <PluginSetting>[
      IntSetting(id: 'settleMs', label: 'Utterance length', min: 10, max: 500, defaultValue: 40),
    ],
  );

  @override
  Future<void> register(PluginContext context) async {
    final Object? raw = context.readSetting('settleMs');
    final int settleMs = raw is int ? raw : 40;
    context.bind<TtsEngine>(SilentTtsEngine(settle: Duration(milliseconds: settleMs)));
    context.log('example_tts registered');
  }
}
