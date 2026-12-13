import 'book_source.dart';
import 'rule_book_source.dart';
import 'source_rule.dart';

/// What one request did, kept for the debug panel.
///
/// A probe answers "why did this rule return nothing?" without the user
/// opening a proxy: every probe step records the URL it hit, how long it took,
/// how big the body was and how it started.
final class ProbeTrace {
  const ProbeTrace({
    required this.url,
    required this.characters,
    required this.elapsed,
    required this.preview,
  });

  final Uri url;

  /// Body length in characters, not bytes; the engine caps by characters.
  final int characters;
  final Duration elapsed;

  /// First [previewLength] characters of the body, newlines flattened.
  final String preview;

  static const int previewLength = 240;

  @override
  String toString() => 'ProbeTrace($url, $characters chars, ${elapsed.inMilliseconds}ms)';
}

/// A probe outcome: either a value, or the reason there is none.
///
/// Both failure modes keep the trace: a rule can fetch fine and still match
/// nothing, and that is exactly the case the panel has to explain.
final class ProbeResult<T> {
  const ProbeResult({this.value, this.error, this.trace});

  const ProbeResult.failure(this.error, {this.trace}) : value = null;

  final T? value;
  final String? error;
  final ProbeTrace? trace;

  bool get isOk => error == null;

  @override
  String toString() => isOk ? 'ProbeResult(ok)' : 'ProbeResult($error)';
}

/// Runs a [SourceRule] step by step and reports what happened at each hop.
///
/// The probe deliberately reuses [RuleBookSource] instead of re-implementing
/// selection: a debug panel that behaves differently from the reader would
/// debug the wrong thing.
final class SourceProbe {
  SourceProbe({required this.rule, required PageFetcher fetch, this.allowPrivateHosts = false})
    : _fetch = fetch;

  final SourceRule rule;
  final PageFetcher _fetch;

  /// Debugging a local fixture is legitimate; production passes `false`.
  final bool allowPrivateHosts;

  ProbeTrace? _lastTrace;

  Future<ProbeResult<List<SearchResult>>> search(String keyword) {
    return _run<List<SearchResult>>((RuleBookSource source) => source.search(keyword));
  }

  Future<ProbeResult<BookOutline>> outline(String bookUrl) {
    return _run<BookOutline>((RuleBookSource source) => source.outline(bookUrl));
  }

  Future<ProbeResult<String>> chapter(String chapterUrl) {
    return _run<String>((RuleBookSource source) => source.chapterText(chapterUrl));
  }

  Future<ProbeResult<T>> _run<T>(Future<T> Function(RuleBookSource source) step) async {
    _lastTrace = null;
    final RuleBookSource source = RuleBookSource(
      rule: rule,
      fetch: _recordingFetch,
      allowPrivateHosts: allowPrivateHosts,
      allowedHosts: <String>{Uri.parse(rule.baseUrl).host},
    );
    try {
      return ProbeResult<T>(value: await step(source), trace: _lastTrace);
    } on SourceException catch (error) {
      return ProbeResult<T>.failure(error.message, trace: _lastTrace);
    } on Object catch (error) {
      // Network failures arrive as socket/http exceptions; a probe must show
      // them instead of letting them escape to the UI.
      return ProbeResult<T>.failure('$error', trace: _lastTrace);
    }
  }

  Future<String> _recordingFetch(Uri url) async {
    final Stopwatch watch = Stopwatch()..start();
    final String body = await _fetch(url);
    watch.stop();
    _lastTrace = ProbeTrace(
      url: url,
      characters: body.length,
      elapsed: watch.elapsed,
      preview: body.replaceAll(RegExp(r'\s+'), ' ').trim(),
    );
    return body;
  }
}
