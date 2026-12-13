import 'package:modoo_core/modoo_core.dart';

/// A parsed source rule (JSON on disk, [SourceRule] in memory).
///
/// `fromJson` validates every field the engine dereferences, so a malformed
/// rule fails at import time instead of during a page turn.
final class SourceRule {
  const SourceRule({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.searchUrl,
    required this.outlineSelector,
    required this.chapterTextSelector,
    this.searchListSelector,
    this.searchTitleSelector,
    this.searchUrlSelector,
    this.enabled = true,
    this.requiresJs = false,
  });

  factory SourceRule.fromJson(Map<String, Object?> json) {
    String need(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw ParseException('source rule is missing the "$key" field');
      }
      return value.trim();
    }

    String? optional(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! String || value.trim().isEmpty) {
        throw ParseException('source rule field "$key" must be a non-empty string');
      }
      return value.trim();
    }

    final String? list = optional('searchListSelector');
    final String? title = optional('searchTitleSelector');
    final String? url = optional('searchUrlSelector');
    // A JSON search needs all three: a list to iterate plus where to read the
    // title and the link on each item. Half a trio can only produce empty
    // results, which is the failure mode this project tries hardest to avoid.
    if ((list == null) != (title == null) || (list == null) != (url == null)) {
      throw const ParseException(
        'searchListSelector, searchTitleSelector and searchUrlSelector must be given together',
      );
    }

    return SourceRule(
      id: need('id'),
      name: need('name'),
      baseUrl: need('baseUrl'),
      searchUrl: need('searchUrl'),
      outlineSelector: need('outlineSelector'),
      chapterTextSelector: need('chapterTextSelector'),
      searchListSelector: list,
      searchTitleSelector: title,
      searchUrlSelector: url,
      enabled: json['enabled'] as bool? ?? true,
      requiresJs: json['requiresJs'] as bool? ?? false,
    );
  }

  final String id;
  final String name;
  final String baseUrl;

  /// Search URL template; `{keyword}` and `{page}` are substituted.
  final String searchUrl;
  final String outlineSelector;
  final String chapterTextSelector;

  /// Optional JSON search trio (`@json:` paths).
  ///
  /// Many search endpoints answer with JSON instead of HTML. CSS selectors
  /// cannot read them, so a rule may point at the array to iterate and at the
  /// title / link field inside each item. When all three are null the engine
  /// falls back to [outlineSelector] on the HTML body.
  final String? searchListSelector;
  final String? searchTitleSelector;
  final String? searchUrlSelector;

  /// True when the rule can search a JSON endpoint.
  bool get hasJsonSearch => searchListSelector != null;

  final bool enabled;

  /// True when any selector is `@js:`; the UI warns before enabling such rules.
  final bool requiresJs;

  SourceRule copyWith({bool? enabled}) => SourceRule(
    id: id,
    name: name,
    baseUrl: baseUrl,
    searchUrl: searchUrl,
    outlineSelector: outlineSelector,
    chapterTextSelector: chapterTextSelector,
    searchListSelector: searchListSelector,
    searchTitleSelector: searchTitleSelector,
    searchUrlSelector: searchUrlSelector,
    enabled: enabled ?? this.enabled,
    requiresJs: requiresJs,
  );
}
