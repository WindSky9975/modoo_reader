import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modoo_reader_engine/modoo_reader_engine.dart';
import 'package:modoo_ui/modoo_ui.dart';

void main() {
  test('readerTextStyle carries every metric the paginator measured', () {
    const LayoutSpec spec = LayoutSpec(
      fontFamily: 'serif',
      fontSize: 21,
      lineHeight: 1.8,
      letterSpacing: 0.4,
    );
    final TextStyle style = readerTextStyle(spec);

    expect(style.fontFamily, 'serif');
    expect(style.fontSize, 21);
    expect(style.height, 1.8);
    expect(style.letterSpacing, 0.4);
  });

  test('readerTextAlign follows the layout spec', () {
    expect(readerTextAlign(const LayoutSpec()), TextAlign.start);
    expect(
      readerTextAlign(const LayoutSpec(textAlign: LayoutTextAlign.justify)),
      TextAlign.justify,
    );
  });

  test('readerTextSpan leaves plain text alone without the squeeze flag', () {
    final TextSpan span = readerTextSpan(const LayoutSpec(fontSize: 20), '他说：“你好。”');

    expect(span.children, isNull);
    expect(span.text, '他说：“你好。”');
  });

  test('readerTextSpan squeezes punctuation by half an em', () {
    const LayoutSpec spec = LayoutSpec(fontSize: 20, letterSpacing: 0.4, flags: 1);
    final TextSpan span = readerTextSpan(spec, '你好，世界');

    final List<String?> texts = span.children!
        .cast<TextSpan>()
        .map((TextSpan child) => child.text)
        .toList();
    expect(texts, <String>['你好', '，', '世界']);

    final TextSpan squeezed = span.children!.cast<TextSpan>().elementAt(1);
    expect(squeezed.style?.letterSpacing, closeTo(0.4 - 10, 0.001));
    // The glyph keeps its size; only the advance shrinks.
    expect(squeezed.style?.fontSize, 20);
  });
}
