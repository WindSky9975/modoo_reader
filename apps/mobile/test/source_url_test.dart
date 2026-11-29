import 'package:flutter_test/flutter_test.dart';
import 'package:modoo_reader/src/features/sources/source_fetcher.dart';

void main() {
  group('parseRuleUrl', () {
    test('accepts http and https rule files', () {
      expect(parseRuleUrl('http://example.com/rules.json').host, 'example.com');
      expect(parseRuleUrl('  https://example.com/a/rules.json  ').path, '/a/rules.json');
    });

    test('rejects a scheme that would read a local file', () {
      // Importing a rule must not become "read any file on the device".
      expect(() => parseRuleUrl('file:///sdcard/rules.json'), throwsFormatException);
      expect(() => parseRuleUrl('javascript:alert(1)'), throwsFormatException);
      expect(() => parseRuleUrl('content://media/rules.json'), throwsFormatException);
    });

    test('rejects text that is not a URL at all', () {
      expect(() => parseRuleUrl('rules.json'), throwsFormatException);
      expect(() => parseRuleUrl('   '), throwsFormatException);
    });
  });
}
