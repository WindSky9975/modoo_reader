import 'package:modoo_example_hello/modoo_example_hello.dart';
import 'package:modoo_plugin_api/modoo_plugin_api.dart';
import 'package:test/test.dart';

void main() {
  test('exposes a stable manifest', () {
    final ModooPlugin plugin = createPlugin();
    expect(plugin.manifest.id, 'modoo.example.hello');
    expect(plugin.manifest.version, '0.1.0');
    expect(plugin.manifest.capabilities, isEmpty);
    expect(plugin.manifest.sdkConstraint, ModooPluginApi.versionRange);
    expect(plugin.manifest.settings.map((PluginSetting setting) => setting.id), <String>[
      'verbose',
      'greeting',
    ]);
  });

  test('registering only logs', () async {
    final _RecordingContext context = _RecordingContext();
    await createPlugin().register(context);
    expect(context.logged, <String>['example_hello registered']);
    expect(context.bound, isEmpty);
  });
}

final class _RecordingContext implements PluginContext {
  final List<String> logged = <String>[];
  final List<Object> bound = <Object>[];

  @override
  void bind<T>(T service, {Set<Type>? types}) => bound.add(service as Object);

  @override
  T? resolve<T>() => null;

  @override
  void log(String message) => logged.add(message);

  @override
  Object? readSetting(String key) => null;
}
