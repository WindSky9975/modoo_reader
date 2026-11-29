import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modoo_ui/modoo_ui.dart';

void main() {
  group('contrastRatio', () {
    test('black on white is the maximum ratio', () {
      expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
    });

    test('a colour against itself is 1', () {
      expect(contrastRatio(const Color(0xFF8C5A2B), const Color(0xFF8C5A2B)), 1);
    });

    test('the ratio is symmetric', () {
      const Color a = Color(0xFF1F1B16);
      const Color b = Color(0xFFFDFBF7);
      expect(contrastRatio(a, b), closeTo(contrastRatio(b, a), 1e-9));
    });
  });

  group('palettes', () {
    // Reading is a long-form task: body text has to clear AA on every theme,
    // including the two night variants where a "muted grey" often falls short.
    for (final AppThemeVariant variant in AppThemeVariant.values) {
      final AppPalette palette = AppPalette.of(variant);

      test('${variant.name} body text clears AA', () {
        expect(
          contrastRatio(palette.foreground, palette.background),
          greaterThanOrEqualTo(minimumBodyContrast),
          reason: '${variant.name} foreground on background is too faint',
        );
      });

      test('${variant.name} secondary text clears large-text AA', () {
        expect(
          contrastRatio(palette.muted, palette.background),
          greaterThanOrEqualTo(minimumLargeTextContrast),
          reason: '${variant.name} muted text is too faint',
        );
      });

      test('${variant.name} accent is distinguishable from the background', () {
        expect(
          contrastRatio(palette.accent, palette.background),
          greaterThanOrEqualTo(minimumLargeTextContrast),
          reason: '${variant.name} accent disappears into the page',
        );
      });
    }
  });
}
