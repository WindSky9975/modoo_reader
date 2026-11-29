import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Minimum contrast ratio for body text under WCAG 2.1 level AA.
const double minimumBodyContrast = 4.5;

/// Minimum contrast ratio for large text and UI surfaces under AA.
const double minimumLargeTextContrast = 3;

/// WCAG relative contrast between two opaque colours, from 1 to 21.
///
/// Used by the palette tests instead of eyeballing screenshots: a theme that
/// fails here is unreadable in sunlight, and no amount of screenshot review
/// catches that reliably.
double contrastRatio(Color foreground, Color background) {
  final double a = _relativeLuminance(foreground);
  final double b = _relativeLuminance(background);
  final double lighter = math.max(a, b);
  final double darker = math.min(a, b);
  return (lighter + 0.05) / (darker + 0.05);
}

double _relativeLuminance(Color color) {
  double channel(double value) =>
      value <= 0.03928 ? value / 12.92 : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b);
}
