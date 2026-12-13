import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:modoo_l10n/modoo_l10n.dart';
import 'package:modoo_source_engine/modoo_source_engine.dart';
import 'package:modoo_ui/modoo_ui.dart';

import 'source_fetcher.dart';

/// Walks one rule step by step: search, then outline, then chapter text.
///
/// A source that "returns nothing" has three very different causes — the page
/// never loaded, the selector matched nothing, or the match has no `href` — and
/// a snackbar cannot tell them apart. This page shows the request that was
/// made and the start of what came back, so a broken rule is diagnosable
/// without a proxy.
class SourceDebugPage extends StatefulWidget {
  const SourceDebugPage({required this.rule, super.key});

  final SourceRule rule;

  @override
  State<SourceDebugPage> createState() => _SourceDebugPageState();
}

class _SourceDebugPageState extends State<SourceDebugPage> {
  final TextEditingController _keyword = TextEditingController();

  late final SourceProbe _probe = SourceProbe(
    rule: widget.rule,
    fetch: fetchSourcePage,
    // Debug builds may target a loopback fixture; release keeps the SSRF guard.
    allowPrivateHosts: kDebugMode,
  );

  ProbeResult<List<SearchResult>>? _search;
  ProbeResult<BookOutline>? _outline;
  ProbeResult<String>? _chapter;
  bool _busy = false;

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ModooLocalizations strings = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(widget.rule.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          ModooSectionHeader(title: strings.sourcesDebug),
          Text(widget.rule.baseUrl, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: _keyword,
            decoration: InputDecoration(
              labelText: strings.sourcesKeyword,
              border: const OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.search,
            onSubmitted: (String value) => _runSearch(value),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              FilledButton.icon(
                onPressed: _busy ? null : () => _runSearch(_keyword.text),
                icon: const Icon(Icons.play_arrow),
                label: Text(strings.sourcesTest),
              ),
              const SizedBox(width: 12),
              if (_busy)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (_search != null) ...<Widget>[
            const SizedBox(height: 16),
            _TraceCard(trace: _search!.trace, error: _search!.error),
            const SizedBox(height: 12),
            _ResultList(
              hits: _search!.value ?? const <SearchResult>[],
              emptyLabel: strings.sourcesNoResults,
              onTap: _runOutline,
            ),
          ],
          if (_outline != null) ...<Widget>[
            const SizedBox(height: 24),
            _TraceCard(trace: _outline!.trace, error: _outline!.error),
            const SizedBox(height: 12),
            ModooSectionHeader(title: strings.sourcesDebugChapters),
            for (final OutlineChapter chapter
                in _outline!.value?.chapters ?? const <OutlineChapter>[])
              ListTile(
                dense: true,
                title: Text(chapter.title),
                subtitle: Text(chapter.url, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => _runChapter(chapter.url),
              ),
          ],
          if (_chapter != null) ...<Widget>[
            const SizedBox(height: 24),
            _TraceCard(trace: _chapter!.trace, error: _chapter!.error),
            if (_chapter!.value != null) ...<Widget>[
              const SizedBox(height: 12),
              SelectableText(_chapter!.value!),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _runSearch(String raw) async {
    final String keyword = raw.trim();
    if (keyword.isEmpty || _busy) return;
    setState(() => _busy = true);
    final ProbeResult<List<SearchResult>> result = await _probe.search(keyword);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _search = result;
      // A new search invalidates everything downstream of the old one.
      _outline = null;
      _chapter = null;
    });
  }

  Future<void> _runOutline(SearchResult hit) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ProbeResult<BookOutline> result = await _probe.outline(hit.bookUrl);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outline = result;
      _chapter = null;
    });
  }

  Future<void> _runChapter(String url) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ProbeResult<String> result = await _probe.chapter(url);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _chapter = result;
    });
  }
}

/// One request: URL, size, time, and the start of the body.
class _TraceCard extends StatelessWidget {
  const _TraceCard({required this.trace, required this.error});

  final ProbeTrace? trace;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final ModooLocalizations strings = context.l10n;
    final ProbeTrace? trace = this.trace;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (error != null)
              Text(
                strings.sourcesFailed(error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else if (trace == null)
              Text(strings.sourcesFailed(strings.errorGeneric))
            else ...<Widget>[
              Text(strings.sourcesDebugRequest, style: Theme.of(context).textTheme.labelMedium),
              SelectableText(trace.url.toString()),
              const SizedBox(height: 6),
              Text(
                '${strings.sourcesDebugSize(trace.characters)} · '
                '${strings.sourcesDebugTime(trace.elapsed.inMilliseconds)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Text(strings.sourcesDebugBody, style: Theme.of(context).textTheme.labelMedium),
              SelectableText(
                trace.preview,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 6,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResultList extends StatelessWidget {
  const _ResultList({required this.hits, required this.emptyLabel, required this.onTap});

  final List<SearchResult> hits;
  final String emptyLabel;
  final ValueChanged<SearchResult> onTap;

  @override
  Widget build(BuildContext context) {
    if (hits.isEmpty) {
      return Text(emptyLabel, style: Theme.of(context).textTheme.bodySmall);
    }
    return Column(
      children: <Widget>[
        for (final SearchResult hit in hits)
          ListTile(
            dense: true,
            title: Text(hit.title),
            subtitle: Text(hit.bookUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => onTap(hit),
          ),
      ],
    );
  }
}
