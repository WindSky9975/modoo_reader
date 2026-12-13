import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_l10n/modoo_l10n.dart';
import 'package:modoo_source_engine/modoo_source_engine.dart';
import 'package:modoo_ui/modoo_ui.dart';

import '../../providers/app_providers.dart';
import 'source_debug_page.dart';
import 'source_fetcher.dart';

/// Manage the book-source rules the user imported.
///
/// The app ships no rules: importing one is the only way a source exists, which
/// is what keeps the project on the "tool, not a bookstore" side of the line.
class SourceRulesPage extends ConsumerWidget {
  const SourceRulesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<SourceRule>> rules = ref.watch(sourceRulesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.sourcesTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showImportOptions(context, ref),
        icon: const Icon(Icons.add_link),
        label: Text(context.l10n.sourcesImport),
      ),
      body: rules.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace _) => ModooEmptyState(
          title: context.l10n.sourcesTitle,
          message: context.l10n.sourcesInvalid,
          icon: Icons.error_outline,
        ),
        data: (List<SourceRule> items) {
          if (items.isEmpty) {
            return ModooEmptyState(
              title: context.l10n.sourcesTitle,
              message: context.l10n.sourcesEmpty,
              icon: Icons.rss_feed,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: items.length,
            separatorBuilder: (BuildContext context, int index) => const Divider(height: 1),
            itemBuilder: (BuildContext context, int index) {
              final SourceRule rule = items[index];
              return ListTile(
                leading: const Icon(Icons.rss_feed),
                title: Text(rule.name),
                subtitle: Text(
                  rule.enabled
                      ? Uri.parse(rule.baseUrl).host
                      : '${Uri.parse(rule.baseUrl).host} · ${context.l10n.sourcesDisabled}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Switch(
                      value: rule.enabled,
                      onChanged: (bool value) => _toggle(context, ref, rule, value),
                    ),
                    IconButton(
                      tooltip: context.l10n.sourcesTest,
                      icon: const Icon(Icons.play_circle_outline),
                      onPressed: rule.enabled ? () => _test(context, rule) : null,
                    ),
                    IconButton(
                      tooltip: context.l10n.sourcesDebug,
                      icon: const Icon(Icons.bug_report_outlined),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) => SourceDebugPage(rule: rule),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.sourceDelete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _remove(context, ref, rule),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Two ways in: paste the JSON, or fetch it from a URL.
  Future<void> _showImportOptions(BuildContext context, WidgetRef ref) async {
    final ModooLocalizations strings = context.l10n;
    final _ImportMode? mode = await showModalBottomSheet<_ImportMode>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.content_paste),
              title: Text(strings.sourcesImportHint),
              onTap: () => Navigator.of(sheetContext).pop(_ImportMode.paste),
            ),
            ListTile(
              leading: const Icon(Icons.link),
              title: Text(strings.sourcesImportUrl),
              subtitle: Text(strings.sourcesUrlHint),
              onTap: () => Navigator.of(sheetContext).pop(_ImportMode.url),
            ),
          ],
        ),
      ),
    );
    if (mode == null || !context.mounted) return;
    switch (mode) {
      case _ImportMode.paste:
        await _import(context, ref);
      case _ImportMode.url:
        await _importFromUrl(context, ref);
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final ModooLocalizations strings = context.l10n;
    final String? text = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => _TextPromptDialog(
        title: strings.sourcesImport,
        hint: strings.sourcesImportHint,
        confirmLabel: strings.sourcesImport,
        cancelLabel: strings.cancel,
        maxLines: 8,
        minLines: 4,
      ),
    );
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    await _store(context, ref, text);
  }

  /// Fetch a rule file from a URL and import it.
  ///
  /// Rules are data, so hosting them on a static file is the common way to share
  /// one; importing by URL is exactly the same code path after the bytes arrive.
  Future<void> _importFromUrl(BuildContext context, WidgetRef ref) async {
    final ModooLocalizations strings = context.l10n;
    final String? url = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => _TextPromptDialog(
        title: strings.sourcesImportUrl,
        hint: strings.sourcesUrlHint,
        confirmLabel: strings.sourcesImport,
        cancelLabel: strings.cancel,
        autofocus: true,
        keyboardType: TextInputType.url,
      ),
    );
    if (url == null || url.trim().isEmpty || !context.mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    final String body;
    try {
      body = await fetchSourcePage(parseRuleUrl(url));
    } on FormatException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(strings.sourcesFailed(error.message))));
      return;
    } on Object catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(strings.sourcesFailed('$error'))));
      return;
    }
    if (!context.mounted) return;
    await _store(context, ref, body);
  }

  /// Parse [text] and merge it into the stored rules.
  Future<void> _store(BuildContext context, WidgetRef ref, String text) async {
    final ModooLocalizations strings = context.l10n;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    final List<Map<String, Object?>> incoming;
    try {
      incoming = _decodeRules(text);
    } on FormatException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(strings.sourcesInvalidReason(error.message))));
      return;
    }

    final List<Map<String, Object?>> stored = await _readRaw(ref);
    final Set<String> incomingIds = <String>{
      for (final Map<String, Object?> rule in incoming) '${rule['id']}',
    };
    final List<Map<String, Object?>> merged = <Map<String, Object?>>[
      ...stored.where((Map<String, Object?> rule) => !incomingIds.contains('${rule['id']}')),
      ...incoming,
    ];
    await _writeRaw(ref, merged);
    ref.invalidate(sourceRulesProvider);
    messenger.showSnackBar(SnackBar(content: Text(strings.sourcesSaved(incoming.length))));
  }

  /// Flip `enabled` in the stored JSON instead of rewriting from the model, so
  /// fields this build does not know about survive a round trip.
  Future<void> _toggle(BuildContext context, WidgetRef ref, SourceRule rule, bool value) async {
    final List<Map<String, Object?>> stored = await _readRaw(ref);
    await _writeRaw(ref, <Map<String, Object?>>[
      for (final Map<String, Object?> item in stored)
        if ('${item['id']}' == rule.id) <String, Object?>{...item, 'enabled': value} else item,
    ]);
    ref.invalidate(sourceRulesProvider);
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, SourceRule rule) async {
    final ModooLocalizations strings = context.l10n;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final List<Map<String, Object?>> stored = await _readRaw(ref);
    await _writeRaw(
      ref,
      stored.where((Map<String, Object?> item) => '${item['id']}' != rule.id).toList(),
    );
    ref.invalidate(sourceRulesProvider);
    messenger.showSnackBar(SnackBar(content: Text(strings.sourceDeleted(rule.name))));
  }

  Future<void> _test(BuildContext context, SourceRule rule) async {
    final ModooLocalizations strings = context.l10n;
    final String? keyword = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => _TextPromptDialog(
        title: strings.sourcesTest,
        hint: strings.sourcesKeyword,
        confirmLabel: strings.sourcesTest,
        cancelLabel: strings.cancel,
        autofocus: true,
      ),
    );
    if (keyword == null || keyword.trim().isEmpty || !context.mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    String summary;
    try {
      final RuleBookSource source = RuleBookSource(
        rule: rule,
        fetch: fetchSourcePage,
        // A debug build may point at a loopback fixture; release builds keep the
        // SSRF guard on (see RuleBookSource.allowPrivateHosts).
        allowPrivateHosts: kDebugMode,
      );
      final List<SearchResult> hits = await source.search(keyword.trim());
      summary = hits.isEmpty
          ? strings.sourcesNoResults
          : hits.take(5).map((SearchResult hit) => hit.title).join(' / ');
    } on SourceException catch (error) {
      summary = strings.sourcesFailed(error.message);
    } on Object catch (error) {
      summary = strings.sourcesFailed('$error');
    }
    messenger.showSnackBar(SnackBar(content: Text(summary)));
  }

  Future<List<Map<String, Object?>>> _readRaw(WidgetRef ref) async {
    final String? raw = await ref.read(sourceRulesRepositoryProvider).readRaw();
    if (raw == null || raw.trim().isEmpty) return <Map<String, Object?>>[];
    try {
      return _decodeRules(raw);
    } on FormatException {
      return <Map<String, Object?>>[];
    }
  }

  Future<void> _writeRaw(WidgetRef ref, List<Map<String, Object?>> rules) =>
      ref.read(sourceRulesRepositoryProvider).saveRaw(jsonEncode(rules));
}

/// How a rule set arrives: pasted as text, or fetched from a URL.
enum _ImportMode { paste, url }

/// A one-field prompt.
///
/// The controller lives in this widget's State rather than in the caller: the
/// dialog's exit animation still builds the `TextField`, and disposing the
/// controller right after `showDialog` returns trips
/// `'_dependents.isEmpty': is not true`.
class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.hint,
    required this.confirmLabel,
    required this.cancelLabel,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines = 1,
    this.keyboardType,
  });

  final String title;
  final String hint;
  final String confirmLabel;
  final String cancelLabel;
  final bool autofocus;
  final int maxLines;
  final int minLines;
  final TextInputType? keyboardType;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: widget.autofocus,
        maxLines: widget.maxLines,
        minLines: widget.minLines,
        keyboardType: widget.keyboardType,
        decoration: InputDecoration(hintText: widget.hint),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(widget.cancelLabel)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

List<Map<String, Object?>> _decodeRules(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text.trim());
  } on FormatException catch (error) {
    throw FormatException(error.message);
  }
  final List<Object?> items = switch (decoded) {
    final List<Object?> list => list,
    final Map<String, Object?> single => <Object?>[single],
    _ => throw const FormatException('expected a rule object or an array of them'),
  };
  return <Map<String, Object?>>[
    for (final Object? item in items)
      if (item is Map<String, Object?>)
        item
      else
        throw const FormatException('each entry must be an object'),
  ];
}
