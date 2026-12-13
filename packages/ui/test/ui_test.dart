import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modoo_ui/modoo_ui.dart';

void main() {
  test('every theme variant yields a distinct scaffold background', () {
    final backgrounds = <Color>{
      for (final variant in AppThemeVariant.values) buildAppTheme(variant).scaffoldBackgroundColor,
    };
    expect(backgrounds, hasLength(AppThemeVariant.values.length));
  });

  test('night themes are dark', () {
    expect(AppPalette.of(AppThemeVariant.night).brightness, Brightness.dark);
    expect(AppPalette.of(AppThemeVariant.amoled).brightness, Brightness.dark);
    expect(AppPalette.of(AppThemeVariant.paper).brightness, Brightness.light);
  });

  testWidgets('ModooEmptyState renders text and action', (WidgetTester tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppThemeVariant.paper),
        home: Scaffold(
          body: ModooEmptyState(
            title: '还没有书',
            message: '导入一个 TXT 文件开始阅读。',
            action: FilledButton(onPressed: () => tapped = true, child: const Text('导入书籍')),
          ),
        ),
      ),
    );

    expect(find.text('还没有书'), findsOneWidget);
    expect(find.text('导入一个 TXT 文件开始阅读。'), findsOneWidget);
    await tester.tap(find.text('导入书籍'));
    expect(tapped, isTrue);
  });

  testWidgets('ModooSectionHeader shows the trailing widget', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppThemeVariant.paper),
        home: const Scaffold(
          body: ModooSectionHeader(title: '主题', trailing: Icon(Icons.palette_outlined)),
        ),
      ),
    );

    expect(find.text('主题'), findsOneWidget);
    expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
  });

  group('snippetSpan', () {
    test('splits the snippet around the match', () {
      final span = snippetSpan(snippet: '风从北面来，带着湿气。', matchStart: 0, matchLength: 5);
      final children = span.children!;
      expect((children[0] as TextSpan).text, '风从北面来');
      expect((children[0] as TextSpan).style?.fontWeight, FontWeight.w600);
      expect((children[1] as TextSpan).text, '，带着湿气。');
    });

    test('keeps the text in front of the match', () {
      final span = snippetSpan(snippet: '第一章 起点   城里的灯亮了。', matchStart: 9, matchLength: 4);
      final children = span.children!;
      expect((children[0] as TextSpan).text, '第一章 起点   ');
      expect((children[1] as TextSpan).text, '城里的灯');
      expect((children[2] as TextSpan).text, '亮了。');
    });

    test('falls back to one span when there is no match to show', () {
      final span = snippetSpan(snippet: '城里的灯亮了。', matchStart: 4, matchLength: 0);
      expect(span.children, isNull);
      expect(span.text, '城里的灯亮了。');
    });

    test('clamps a match that runs past the end', () {
      final span = snippetSpan(snippet: '城里的灯', matchStart: 2, matchLength: 99);
      expect((span.children![0] as TextSpan).text, '城里');
      expect((span.children![1] as TextSpan).text, '的灯');
    });
  });
}
