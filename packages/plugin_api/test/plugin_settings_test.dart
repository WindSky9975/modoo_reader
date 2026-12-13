import 'package:modoo_plugin_api/modoo_plugin_api.dart';
import 'package:test/test.dart';

void main() {
  group('pluginSettingDefault', () {
    test('bool uses its declared default', () {
      expect(pluginSettingDefault(const BoolSetting(id: 'a', label: 'A')), isFalse);
      expect(
        pluginSettingDefault(const BoolSetting(id: 'a', label: 'A', defaultValue: true)),
        isTrue,
      );
    });

    test('int falls back to the minimum and clamps out-of-range defaults', () {
      expect(pluginSettingDefault(const IntSetting(id: 'a', label: 'A', min: 2, max: 9)), 2);
      expect(
        pluginSettingDefault(
          const IntSetting(id: 'a', label: 'A', min: 2, max: 9, defaultValue: 42),
        ),
        9,
      );
    });

    test('select prefers a default that exists, else its first option', () {
      const SelectSetting setting = SelectSetting(
        id: 'a',
        label: 'A',
        options: <SelectOption>[
          SelectOption(value: 'x', label: 'X'),
          SelectOption(value: 'y', label: 'Y'),
        ],
        defaultValue: 'y',
      );
      expect(pluginSettingDefault(setting), 'y');
      expect(
        pluginSettingDefault(
          const SelectSetting(
            id: 'a',
            label: 'A',
            options: <SelectOption>[SelectOption(value: 'x', label: 'X')],
            defaultValue: 'gone',
          ),
        ),
        'x',
      );
      expect(
        pluginSettingDefault(const SelectSetting(id: 'a', label: 'A', options: <SelectOption>[])),
        isNull,
      );
    });

    test('text falls back to the empty string', () {
      expect(pluginSettingDefault(const TextSetting(id: 'a', label: 'A')), '');
      expect(
        pluginSettingDefault(const TextSetting(id: 'a', label: 'A', defaultValue: 'hi')),
        'hi',
      );
    });
  });

  group('resolvePluginSettings', () {
    const List<PluginSetting> declared = <PluginSetting>[
      BoolSetting(id: 'verbose', label: 'Verbose'),
      IntSetting(id: 'size', label: 'Size', min: 12, max: 30),
      SelectSetting(
        id: 'greeting',
        label: 'Greeting',
        options: <SelectOption>[
          SelectOption(value: 'formal', label: 'Hello'),
          SelectOption(value: 'casual', label: 'Hi'),
        ],
      ),
      TextSetting(id: 'nick', label: 'Nick'),
    ];

    test('applies valid stored values', () {
      expect(
        resolvePluginSettings(declared, <String, Object?>{
          'verbose': true,
          'size': 20,
          'greeting': 'casual',
          'nick': 'ada',
        }),
        <String, Object?>{'verbose': true, 'size': 20, 'greeting': 'casual', 'nick': 'ada'},
      );
    });

    test('drops keys the plugin no longer declares', () {
      expect(resolvePluginSettings(declared, <String, Object?>{'removed': 1}), <String, Object?>{
        'verbose': false,
        'size': 12,
        'greeting': 'formal',
        'nick': '',
      });
    });

    test('falls back when the stored value has the wrong type or range', () {
      expect(
        resolvePluginSettings(declared, <String, Object?>{
          'verbose': 'yes',
          'size': 99,
          'greeting': 'rude',
          'nick': 7,
        }),
        <String, Object?>{'verbose': false, 'size': 30, 'greeting': 'formal', 'nick': ''},
      );
    });

    test('accepts a double for an integer setting', () {
      expect(resolvePluginSettings(declared, <String, Object?>{'size': 18.6})['size'], 19);
    });

    test('returns an empty map when nothing is declared', () {
      expect(resolvePluginSettings(const <PluginSetting>[], <String, Object?>{'a': 1}), isEmpty);
    });
  });
}
