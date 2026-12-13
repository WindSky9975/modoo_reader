import 'package:modoo_example_tts/modoo_example_tts.dart';
import 'package:modoo_plugin_api/modoo_plugin_api.dart';
import 'package:test/test.dart';

void main() {
  test('manifest is stable', () {
    final ModooPlugin plugin = createPlugin();
    expect(plugin, isA<ModooPlugin>());
    expect(plugin.manifest.id, 'modoo.example.tts');
    expect(plugin.manifest.version, '0.1.0');
    expect(plugin.manifest.sdkConstraint, ModooPluginApi.versionRange);
    expect(plugin.manifest.capabilities, <Type>{TtsEngine});
    expect(plugin.manifest.settings.map((PluginSetting s) => s.id), <String>['settleMs']);
  });

  group('SilentTtsEngine', () {
    test('emits started then completed for one utterance', () async {
      final SilentTtsEngine engine = SilentTtsEngine(settle: const Duration(milliseconds: 10));
      addTearDown(engine.dispose);

      final List<TtsEvent> events = <TtsEvent>[];
      final Object subscription = engine.events.listen(events.add);
      addTearDown(() => subscription);

      await engine.speak(const Utterance(text: '他站在门口。'));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(events.length, 2);
      expect(events[0], isA<TtsStarted>());
      expect((events[0] as TtsStarted).utterance.text, '他站在门口。');
      expect(events[1], isA<TtsCompleted>());
      expect(engine.spoken.single.text, '他站在门口。');
    });

    test('stop cancels the completion of the current utterance', () async {
      final SilentTtsEngine engine = SilentTtsEngine(settle: const Duration(milliseconds: 50));
      addTearDown(engine.dispose);

      final List<TtsEvent> events = <TtsEvent>[];
      final Object subscription = engine.events.listen(events.add);
      addTearDown(() => subscription);

      await engine.speak(const Utterance(text: '第一句。'));
      await engine.stop();
      await Future<void>.delayed(const Duration(milliseconds: 90));

      expect(events.whereType<TtsCompleted>(), isEmpty);
      expect(events.whereType<TtsStarted>().length, 1);
    });

    test('an empty utterance reports a failure instead of silence', () async {
      final SilentTtsEngine engine = SilentTtsEngine();
      addTearDown(engine.dispose);

      final List<TtsEvent> events = <TtsEvent>[];
      final Object subscription = engine.events.listen(events.add);
      addTearDown(() => subscription);

      await engine.speak(const Utterance(text: '   '));
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(events.single, isA<TtsFailed>());
      expect(engine.spoken, isEmpty);
    });
  });

  test('register binds a TtsEngine seeded from the setting', () async {
    final ExampleTtsPlugin plugin = ExampleTtsPlugin();
    final _RecordingContext context = _RecordingContext(<String, Object?>{'settleMs': 77});

    await plugin.register(context);

    final TtsEngine? resolved = context.resolve<TtsEngine>();
    expect(resolved, isA<SilentTtsEngine>());
    final SilentTtsEngine engine = resolved! as SilentTtsEngine;
    expect(engine.settle, const Duration(milliseconds: 77));
    expect(context.logs, contains('example_tts registered'));
    await engine.dispose();
  });
}

final class _RecordingContext implements PluginContext {
  _RecordingContext(this._settings);

  final Map<String, Object?> _settings;
  final Map<Type, Object> _bound = <Type, Object>{};
  final List<String> logs = <String>[];

  @override
  void bind<T>(T service, {Set<Type> types = const <Type>{}}) {
    _bound[T] = service as Object;
  }

  @override
  T? resolve<T>() => _bound[T] as T?;

  @override
  void log(String message) => logs.add(message);

  @override
  Object? readSetting(String key) => _settings[key];
}
