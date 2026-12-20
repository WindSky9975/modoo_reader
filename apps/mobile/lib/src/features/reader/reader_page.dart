import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_l10n/modoo_l10n.dart';
import 'package:modoo_reader_engine/modoo_reader_engine.dart';
import 'package:modoo_ui/modoo_ui.dart';

import '../../providers/app_providers.dart';
import 'listen_sheet.dart';
import 'notes_markdown.dart';
import 'reading_session_recorder.dart';
import 'tts_controller.dart';

/// Paginated reader.
///
/// Pages are character ranges measured with `TextPainter` (packages/ui) and
/// cached per `layoutHash` (DEVELOPMENT_PLAN §3.5.3). Positions are saved as
/// `(chapterIndex, charOffset)` so changing the font size never loses the
/// reader's place.
class ReaderPage extends ConsumerStatefulWidget {
  const ReaderPage({
    super.key,
    required this.bookId,
    this.minimumSession = const Duration(seconds: 5),
  });

  final int bookId;

  /// Sessions shorter than this are not recorded, so a glance at a book does
  /// not become a row in the statistics.
  final Duration minimumSession;

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage> with TickerProviderStateMixin {
  static const double _verticalPadding = 4;

  /// Hair of tracking keeps CJK punctuation from touching the next glyph.
  static const double _letterSpacing = 0.2;

  PageController _pageController = PageController();

  List<Chapter> _chapters = const <Chapter>[];
  List<PageSpan> _pages = const <PageSpan>[];
  int _chapterIndex = 0;
  int _pageIndex = 0;
  int _restoredOffset = -1;
  bool _restored = false;
  bool _paginating = false;
  bool _paginateScheduled = false;
  Timer? _prefetchTimer;
  String? _paginateError;
  int _paginateToken = 0;
  int _layoutHash = 0;
  Size _contentSize = Size.zero;
  String _cacheKey = '';

  /// Cross-chapter page turn in progress, or null when idle.
  _ChapterTurn? _chapterTurn;
  bool _chapterTurning = false;
  AnimationController? _chapterTurnController;

  /// Whole book text; needed to slice the next chapter for prefetching.
  String _fullText = '';

  /// Owning scaffold, so the drawer button and the table of contents can open
  /// the left drawer without a `Builder` in between.
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Tomato-style immersive reading: the top and bottom chrome are hidden by
  /// default and a tap in the middle of the page toggles them.
  bool _chromeVisible = false;

  /// Where the current tap started; used to tell taps from page swipes.
  Offset? _tapOrigin;
  static const double _tapSlop = 8;

  /// Live pointers, so a two-finger pinch can resize the text.
  ///
  /// Tracked at the pointer level rather than through `GestureDetector`:
  /// `PageView` and `SelectionArea` already compete in the gesture arena, and a
  /// pinch recognizer would lose to the horizontal drag.
  final Map<int, Offset> _pointers = <int, Offset>{};
  double? _pinchStartSpan;
  double? _pinchStartFontSize;

  /// Progress slider position while the reader is dragging it.
  double? _dragProgress;
  Chapter? _scrubTarget;
  int _scrubTargetWithin = 0;
  bool _scrubBusy = false;
  bool _scrubEnding = false;
  int _scrubEpoch = 0;

  /// Pages per chapter for the current layout. Filled by the background
  /// counter so the scrub label can show a whole-book page number instead of
  /// just a page inside the current chapter.
  final Map<int, int> _pageCounts = <int, int>{};
  int _bookPageCount = 0;
  bool _bookPageCountComplete = false;
  int _pageCountToken = 0;
  int? _pageCountKey;

  /// Time spent in this book, flushed to a reading session on [dispose].
  late final ReadingSessionRecorder _session;

  /// Captured in `initState`; `ref` cannot be used from `dispose`.
  late final ProgressRepository _progressRepository;
  late final String _deviceId;

  /// Vertical insets shared by measuring and drawing a page.
  ///
  /// The bottom inset used to add another 8px on top of the system bar and
  /// keep a full `_verticalPadding`; that left more blank space under the last
  /// line than readers expected, so the page uses almost the whole screen.
  static double _topPaddingFor(EdgeInsets insets) => math.max(_verticalPadding, insets.top + 4);

  static double _bottomPaddingFor(EdgeInsets insets) => math.max(0, insets.bottom - 24);

  /// Turns `pageTurnId` into the axis a page swipe moves along.
  static Axis _axisFor(String pageTurnId) {
    // Stored values predate the vertical mode: 'slide' meant horizontal.
    return pageTurnId == 'vertical' ? Axis.vertical : Axis.horizontal;
  }

  @override
  void initState() {
    super.initState();
    // Read the repositories now: `ref` is not usable once the element starts
    // tearing down, and both the last progress save and the session flush run
    // from `dispose`.
    _session = ReadingSessionRecorder(
      repository: ref.read(statsRepositoryProvider),
      bookId: widget.bookId,
      minimum: widget.minimumSession,
    )..start(DateTime.now());
    _progressRepository = ref.read(progressRepositoryProvider);
    _deviceId = ref.read(deviceIdProvider);
    unawaited(_restorePosition());
  }

  @override
  void dispose() {
    _prefetchTimer?.cancel();
    _scrubEpoch++;
    _pageCountToken++;
    _saveProgress();
    unawaited(_session.flush(DateTime.now()));
    _coverSnap?.dispose();
    _chapterTurnController?.dispose();
    _coverOffset.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _restorePosition() async {
    final ReadingProgress? progress = await ref
        .read(progressRepositoryProvider)
        .read(widget.bookId);
    if (!mounted) return;
    setState(() {
      _chapterIndex = progress?.chapterIndex ?? 0;
      _restoredOffset = progress?.charOffset ?? -1;
      _restored = true;
    });
  }

  /// Builds a [LayoutSpec] from the saved typography and the current box.
  ///
  /// Everything that changes line boxes has to come from here: the paginator
  /// and the page painter both read the spec, so a saved setting can never
  /// change one without the other.
  LayoutSpec _spec(ReaderSettings settings) => LayoutSpec(
    fontFamily: _fontFamilyFor(settings.fontFamilyId),
    fontSize: settings.fontSize,
    lineHeight: settings.lineHeight,
    paragraphSpacing: settings.paragraphSpacing,
    horizontalPadding: settings.horizontalPadding,
    verticalPadding: _verticalPadding,
    letterSpacing: _letterSpacing,
    textAlign: settings.textAlignId == 'justify' ? LayoutTextAlign.justify : LayoutTextAlign.start,
    // Toggles live in the flag bitmap so they join the layout hash; changing
    // one must invalidate cached pages (DEVELOPMENT_PLAN §3.5.3).
    flags: settings.punctuationSqueeze ? Flags.punctuationSqueeze : Flags.none,
  );

  /// Maps the stored family id onto a family name the platform resolves.
  ///
  /// 'system' keeps the platform default; the other two are generic families
  /// every Android and desktop install ships, so no font file is bundled
  /// (ADR-0007).
  static String _fontFamilyFor(String fontFamilyId) => switch (fontFamilyId) {
    'serif' => 'serif',
    'monospace' => 'monospace',
    _ => 'System',
  };

  Future<void> _paginate({
    required Chapter chapter,
    required String chapterText,
    required LayoutSpec spec,
    required double width,
    required double height,
    required double firstPageInset,
  }) async {
    final int token = ++_paginateToken;
    final int cacheHash = pageCacheHash(
      spec,
      pageWidth: width,
      pageHeight: height,
      firstPageInset: firstPageInset,
    );
    final String key = '${chapter.index}|$cacheHash';
    if (key == _cacheKey) return;
    _cacheKey = key;
    if (mounted) {
      setState(() {
        _paginating = true;
        _paginateError = null;
      });
    }

    try {
      // Keep the reader where they were: either the position restored from the
      // database, or the character the current page starts at (a font size
      // change re-lays out the whole chapter).
      final int anchor = _restoredOffset >= 0
          ? _restoredOffset
          : (_pages.isEmpty
                ? -1
                : chapter.startOffset + _pages[_pageIndex.clamp(0, _pages.length - 1)].startOffset);
      final List<PageSpan> pages = await _layout(
        chapter,
        chapterText,
        spec,
        width,
        height,
        firstPageInset: firstPageInset,
      );
      if (!mounted || token != _paginateToken) {
        // Superseded: a jump or a font change started a newer run. Clearing the
        // flag matters — the newer run resets the cache key, so the next build
        // has to be allowed to schedule pagination, and while the flag stays set
        // the reader shows its loading state with nothing in flight.
        if (mounted && _pages.isEmpty && _paginating) {
          setState(() => _paginating = false);
        }
        return;
      }
      final int target = anchor >= 0 ? pageIndexForOffset(pages, anchor - chapter.startOffset) : 0;
      setState(() {
        _pages = pages;
        _layoutHash = cacheHash;
        _contentSize = Size(width, height);
        _paginating = false;
        _pageIndex = target.clamp(0, math.max(0, pages.length - 1));
        _restoredOffset = -1;
        if (_pageCountKey == pageCacheHash(spec, pageWidth: width, pageHeight: height)) {
          _pageCounts[chapter.index] = pages.length;
        }
      });
      // The PageView is built from `_pages`, so the controller only has clients
      // after the frame that swaps the list; jump once that frame is done.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pageController.hasClients) return;
        if (_pageController.page?.round() == _pageIndex) return;
        _pageController.jumpToPage(_pageIndex);
      });
      _saveProgress();
      _schedulePrefetch(chapterIndex: chapter.index, spec: spec, width: width, height: height);
    } on Object catch (error, stackTrace) {
      // A failed layout must not leave the reader on a spinner forever.
      if (!mounted || token != _paginateToken) return;
      setState(() {
        _paginating = false;
        _pages = const <PageSpan>[];
        _paginateError = '$error';
      });
      ref.read(loggerProvider).error('pagination failed', error: error, stackTrace: stackTrace);
      _cacheKey = '';
    }
  }

  /// Reads the cached page table for [spec] or measures the chapter and stores
  /// the result.
  Future<List<PageSpan>> _layout(
    Chapter chapter,
    String chapterText,
    LayoutSpec spec,
    double width,
    double height, {
    required double firstPageInset,
    bool writeCache = true,
  }) async {
    final int cacheHash = pageCacheHash(
      spec,
      pageWidth: width,
      pageHeight: height,
      firstPageInset: firstPageInset,
    );
    final PageLayoutRepository cache = ref.read(pageLayoutRepositoryProvider);
    final CachedPageLayout? cached = await cache.read(
      bookId: widget.bookId,
      chapterIndex: chapter.index,
      layoutHash: cacheHash,
    );
    if (!mounted) return const <PageSpan>[];
    if (cached != null && cached.pages.isNotEmpty) {
      return cached.pages
          .map(
            (PageExtent page) => PageSpan(startOffset: page.startOffset, endOffset: page.endOffset),
          )
          .toList(growable: false);
    }

    final List<PageSpan> pages = await ref
        .read(textLayoutEngineProvider)
        .paginate(
          PaginationRequest(
            chapterIndex: chapter.index,
            text: chapterText,
            spec: spec,
            pageWidth: width,
            pageHeight: height,
            firstPageInset: firstPageInset,
          ),
        );
    if (writeCache) {
      unawaited(
        cache
            .write(
              CachedPageLayout(
                bookId: widget.bookId,
                chapterIndex: chapter.index,
                layoutHash: cacheHash,
                pages: pages
                    .map(
                      (PageSpan span) =>
                          PageExtent(startOffset: span.startOffset, endOffset: span.endOffset),
                    )
                    .toList(growable: false),
                computedAt: DateTime.now().toUtc(),
              ),
            )
            .catchError((Object _) {}),
      );
    }
    return pages;
  }

  /// Warms the page cache for the chapter after [chapterIndex] once the reader
  /// stops turning pages.
  ///
  /// Measuring needs the font environment, so it cannot move to a background
  /// isolate and Flutter exposes no idle queue; a short debounce keeps the work
  /// out of the frames the reader is interacting with (DEVELOPMENT_PLAN
  /// §3.5.3). Only the cache is written — no state changes, so a prefetch that
  /// lands late can never move the reader.
  void _schedulePrefetch({
    required int chapterIndex,
    required LayoutSpec spec,
    required double width,
    required double height,
  }) {
    if (_fullText.isEmpty) return;
    final int next = chapterIndex + 1;
    if (next >= _chapters.length) return;
    _prefetchTimer?.cancel();
    _prefetchTimer = Timer(
      const Duration(milliseconds: 700),
      () => unawaited(_prefetch(next, spec, width, height)),
    );
  }

  Future<void> _prefetch(int chapterIndex, LayoutSpec spec, double width, double height) async {
    if (!mounted) return;
    try {
      final Chapter chapter = _chapters[chapterIndex];
      final int start = chapter.startOffset.clamp(0, _fullText.length);
      final int end = chapter.endOffset.clamp(start, _fullText.length);
      if (end <= start) return;
      final double firstPageInset = readerHeadingHeight(chapter.title, spec, width);
      await _layout(
        chapter,
        _fullText.substring(start, end),
        spec,
        width,
        height,
        firstPageInset: firstPageInset,
      );
    } on Object catch (error) {
      // A prefetch is an optimisation; failing it must not surface anywhere.
      ref.read(loggerProvider).debug('prefetch failed for chapter $chapterIndex: $error');
    }
  }

  Chapter? _chapterAt(int index) {
    if (index < 0 || index >= _chapters.length) return null;
    return _chapters[index];
  }

  /// Jumps to [charOffset] inside [chapterIndex] (bookmark navigation).
  void _jumpTo(int chapterIndex, int charOffset) {
    if (_chapters.isEmpty) return;
    _cancelScrub();
    _saveProgress();
    _chapterTurnController?.stop();
    final int target = chapterIndex.clamp(0, _chapters.length - 1);
    setState(() {
      _chapterIndex = target;
      _restoredOffset = _chapters[target].startOffset + charOffset;
      _replacePageController(0);
      _pages = const <PageSpan>[];
      _pageIndex = 0;
      _cacheKey = '';
      _paginating = false;
      _paginateToken++;
      _chapterTurn = null;
      _chapterTurning = false;
      _chromeVisible = false;
    });
  }

  void _goToChapter(int index) {
    if (_chapters.isEmpty) return;
    final int next = index.clamp(0, _chapters.length - 1);
    if (next == _chapterIndex) return;
    _cancelScrub();
    _saveProgress();
    _chapterTurnController?.stop();
    setState(() {
      _chapterIndex = next;
      _replacePageController(0);
      _pages = const <PageSpan>[];
      _pageIndex = 0;
      _cacheKey = '';
      _paginating = false;
      _paginateToken++;
      _chapterTurn = null;
      _chapterTurning = false;
      _chromeVisible = false;
    });
    _saveProgress();
  }

  int _bookLength() {
    if (_fullText.isNotEmpty) return _fullText.length;
    return _chapters.isEmpty ? 0 : _chapters.last.endOffset;
  }

  Chapter? _chapterForOffset(int offset) {
    if (_chapters.isEmpty) return null;
    int lo = 0;
    int hi = _chapters.length - 1;
    while (lo < hi) {
      final int mid = (lo + hi + 1) ~/ 2;
      if (_chapters[mid].startOffset <= offset) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return _chapters[lo];
  }

  void _cancelScrub() {
    _scrubEpoch++;
    _scrubTarget = null;
    _scrubEnding = false;
    _dragProgress = null;
  }

  void _onScrubStart(double value) {
    _scrubEnding = false;
  }

  /// Moves the page while the slider thumb is still under the finger.
  ///
  /// A timer that was reset on every pointer move never fired while the finger
  /// kept moving, so the page only changed on release. The preview now starts
  /// as soon as a different chapter is requested and always keeps working on
  /// the latest request.
  void _onScrubChanged(double value) {
    if (_chapters.isEmpty) return;
    final int bookLength = _bookLength();
    if (bookLength <= 0) return;
    final double clamped = value.clamp(0.0, 1.0);
    final int absolute = (clamped * bookLength).round().clamp(0, bookLength);
    final Chapter? chapter = _chapterForOffset(absolute);
    if (chapter == null) return;
    final int within = (absolute - chapter.startOffset).clamp(0, chapter.length);
    setState(() {
      _dragProgress = clamped;
      _scrubEnding = false;
    });

    if (chapter.index == _chapterIndex && _pages.isNotEmpty) {
      _scrubEpoch++;
      _scrubTarget = null;
      final int page = pageIndexForOffset(_pages, within);
      setState(() {
        _pageIndex = page;
        _pageCounts[chapter.index] = _pages.length;
      });
      _pageController.jumpToPage(page);
      return;
    }

    _scrubTarget = chapter;
    _scrubTargetWithin = within;
    unawaited(_pumpScrubPreview());
  }

  Future<void> _pumpScrubPreview() async {
    if (_scrubBusy) return;
    final Chapter? chapter = _scrubTarget;
    if (chapter == null) return;
    final int epoch = _scrubEpoch;
    _scrubBusy = true;
    bool applied = false;
    try {
      final ({List<PageSpan> pages, int cacheHash})? result = await _layoutForScrub(chapter);
      final Chapter? current = _scrubTarget;
      if (mounted &&
          epoch == _scrubEpoch &&
          result != null &&
          current != null &&
          current.index == chapter.index) {
        final List<PageSpan> pages = result.pages;
        final int page = pageIndexForOffset(pages, _scrubTargetWithin);
        setState(() {
          _paginateToken++;
          _paginating = false;
          _chapterIndex = chapter.index;
          _restoredOffset = -1;
          _pages = pages;
          _pageIndex = page;
          _layoutHash = result.cacheHash;
          _contentSize = Size(_lastContentWidth, _lastContentHeight);
          _cacheKey = '${chapter.index}|${result.cacheHash}';
          _chapterTurn = null;
          _chapterTurning = false;
          _pageCounts[chapter.index] = pages.length;
        });
        _replacePageController(page);
        applied = true;
      }
    } finally {
      _scrubBusy = false;
    }
    if (!mounted) return;
    final Chapter? pending = _scrubTarget;
    if (pending != null && pending.index != chapter.index) {
      unawaited(_pumpScrubPreview());
    } else if (_scrubEnding) {
      _scrubTarget = null;
      _scrubEnding = false;
      if (applied) _saveProgress();
      setState(() => _dragProgress = null);
    }
  }

  Future<({List<PageSpan> pages, int cacheHash})?> _layoutForScrub(Chapter chapter) async {
    final LayoutSpec? spec = _lastSpec;
    if (spec == null || _lastContentWidth <= 0 || _lastContentHeight <= 0) return null;
    final int start = chapter.startOffset.clamp(0, _fullText.length);
    final int end = chapter.endOffset.clamp(start, _fullText.length);
    final String chapterText = _fullText.substring(start, end);
    final double firstPageInset = readerHeadingHeight(chapter.title, spec, _lastContentWidth);
    final int cacheHash = pageCacheHash(
      spec,
      pageWidth: _lastContentWidth,
      pageHeight: _lastContentHeight,
      firstPageInset: firstPageInset,
    );
    try {
      final List<PageSpan> pages = await _layout(
        chapter,
        chapterText,
        spec,
        _lastContentWidth,
        _lastContentHeight,
        firstPageInset: firstPageInset,
        writeCache: false,
      );
      return (pages: pages, cacheHash: cacheHash);
    } on Object catch (error) {
      ref.read(loggerProvider).debug('scrub preview failed for chapter ${chapter.index}: $error');
      return null;
    }
  }

  void _onScrubEnd(double value) {
    if (_chapters.isEmpty) return;
    final int bookLength = _bookLength();
    if (bookLength <= 0) return;
    final double clamped = value.clamp(0.0, 1.0);
    final int absolute = (clamped * bookLength).round().clamp(0, bookLength);
    final Chapter? chapter = _chapterForOffset(absolute);
    if (chapter == null) return;
    final int within = (absolute - chapter.startOffset).clamp(0, chapter.length);
    if (chapter.index == _chapterIndex && _pages.isNotEmpty) {
      _scrubEpoch++;
      _scrubTarget = null;
      _scrubEnding = false;
      final int page = pageIndexForOffset(_pages, within);
      setState(() {
        _pageIndex = page;
        _pageCounts[chapter.index] = _pages.length;
        _dragProgress = null;
      });
      _pageController.jumpToPage(page);
      _saveProgress();
      return;
    }
    _scrubTarget = chapter;
    _scrubTargetWithin = within;
    _scrubEnding = true;
    unawaited(_pumpScrubPreview());
  }

  int? _bookPageNumber(int chapterIndex, int pageInChapter) {
    int before = 0;
    for (final Chapter chapter in _chapters) {
      if (chapter.index >= chapterIndex) break;
      final int? count = _pageCounts[chapter.index];
      if (count == null) return null;
      before += count;
    }
    return before + pageInChapter + 1;
  }

  String _overallPageLabel() {
    final int? overall = _bookPageNumber(_chapterIndex, _pageIndex);
    if (overall == null) {
      return _pages.isEmpty ? '0/0' : '${_pageIndex + 1}/${_pages.length}';
    }
    if (_bookPageCountComplete && _bookPageCount > 0) {
      return '$overall/$_bookPageCount';
    }
    return '$overall';
  }

  void _ensurePageCounts(int key, LayoutSpec spec, double width, double height) {
    if (_pageCountKey == key) return;
    _pageCountKey = key;
    _pageCounts.clear();
    _bookPageCount = 0;
    _bookPageCountComplete = false;
    final int token = ++_pageCountToken;
    unawaited(_countAllPages(token: token, spec: spec, width: width, height: height));
  }

  Future<void> _countAllPages({
    required int token,
    required LayoutSpec spec,
    required double width,
    required double height,
  }) async {
    final List<Chapter> chapters = List<Chapter>.of(_chapters);
    final Map<int, int> counts = <int, int>{};
    final PageLayoutRepository cache = ref.read(pageLayoutRepositoryProvider);
    final TextLayoutEngine engine = ref.read(textLayoutEngineProvider);
    for (final Chapter chapter in chapters) {
      if (!mounted || token != _pageCountToken) return;
      while (mounted && token == _pageCountToken && _dragProgress != null && !_scrubEnding) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      if (!mounted || token != _pageCountToken) return;
      final int start = chapter.startOffset.clamp(0, _fullText.length);
      final int end = chapter.endOffset.clamp(start, _fullText.length);
      final double firstPageInset = readerHeadingHeight(chapter.title, spec, width);
      final int cacheHash = pageCacheHash(
        spec,
        pageWidth: width,
        pageHeight: height,
        firstPageInset: firstPageInset,
      );
      try {
        final CachedPageLayout? cached = await cache.read(
          bookId: widget.bookId,
          chapterIndex: chapter.index,
          layoutHash: cacheHash,
        );
        if (!mounted || token != _pageCountToken) return;
        if (cached != null && cached.pages.isNotEmpty) {
          counts[chapter.index] = cached.pages.length;
        } else {
          final List<PageSpan> pages = await engine.paginate(
            PaginationRequest(
              chapterIndex: chapter.index,
              text: _fullText.substring(start, end),
              spec: spec,
              pageWidth: width,
              pageHeight: height,
              firstPageInset: firstPageInset,
            ),
          );
          counts[chapter.index] = pages.length;
        }
      } on Object catch (error) {
        ref.read(loggerProvider).debug('page count failed for chapter ${chapter.index}: $error');
        counts[chapter.index] = 0;
      }
      if (!mounted || token != _pageCountToken) return;
      _pageCounts[chapter.index] = counts[chapter.index] ?? 0;
      if (_dragProgress != null && (counts.length % 8 == 0 || counts.length == chapters.length)) {
        setState(() {});
      }
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    if (!mounted || token != _pageCountToken) return;
    final int total = counts.values.fold<int>(0, (int sum, int value) => sum + value);
    setState(() {
      _pageCounts
        ..clear()
        ..addAll(counts);
      _bookPageCount = total;
      _bookPageCountComplete = counts.length == chapters.length;
    });
  }

  /// Everything the speech controller needs for the chapter on screen.
  ///
  /// Offsets are chapter-relative: a saved progress offset is book-relative, so
  /// the chapter's `startOffset` is subtracted once, here.
  ({String title, String text, int from, int chapterIndex})? _listenPayload() {
    final Chapter? chapter = _chapterAt(_chapterIndex);
    final String? book = ref.read(bookTextProvider(widget.bookId)).value;
    if (chapter == null || book == null || book.isEmpty) return null;
    final int start = chapter.startOffset.clamp(0, book.length);
    final int nextStart = _chapterIndex + 1 < _chapters.length
        ? _chapters[_chapterIndex + 1].startOffset
        : book.length;
    final int end = nextStart.clamp(start, book.length);
    final int absolute = _pages.isEmpty
        ? start
        : _pages[_pageIndex.clamp(0, _pages.length - 1)].startOffset;
    return (
      title: chapter.title,
      text: book.substring(start, end),
      from: (absolute - start).clamp(0, end - start),
      chapterIndex: _chapterIndex,
    );
  }

  Future<void> _openListen() async {
    final ({String title, String text, int from, int chapterIndex})? payload = _listenPayload();
    if (payload == null) return;
    await showListenSheet(
      context,
      title: payload.title,
      text: payload.text,
      from: payload.from,
      chapterIndex: payload.chapterIndex,
    );
  }

  /// Keeps the page in step with the sentence being spoken.
  void _followSpeech(TtsState speech) {
    final Chapter? chapter = _chapterAt(speech.chapterIndex);
    if (chapter == null || !speech.playing) return;
    final int absolute = chapter.startOffset + speech.segmentStart;
    final bool sameChapter = speech.chapterIndex == _chapterIndex;
    final bool visible =
        sameChapter &&
        _pageIndex < _pages.length &&
        absolute >= _pages[_pageIndex].startOffset &&
        absolute < _pages[_pageIndex].endOffset;
    if (!visible) _jumpTo(speech.chapterIndex, speech.segmentStart);
  }

  /// When a chapter is read to the end, carry on with the next one.
  void _continueListening() {
    if (_chapterIndex + 1 >= _chapters.length) return;
    _goToChapter(_chapterIndex + 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ({String title, String text, int from, int chapterIndex})? payload = _listenPayload();
      if (payload == null) return;
      ref
          .read(ttsControllerProvider.notifier)
          .start(
            title: payload.title,
            text: payload.text,
            from: payload.from,
            chapterIndex: payload.chapterIndex,
          );
    });
  }

  void _onPageChanged(int index) {
    setState(() => _pageIndex = index);
    // Characters the reader moved through, for the statistics screen. It is an
    // upper bound: a page that only got skimmed still counts once.
    if (index >= 0 && index < _pages.length) {
      final PageSpan page = _pages[index];
      _session.addCharacters(page.endOffset - page.startOffset);
    }
    _saveProgress();
  }

  /// Fire-and-forget: losing a position is annoying, blocking a page turn is
  /// worse.
  void _saveProgress() {
    if (!_restored || _chapters.isEmpty || _pages.isEmpty) return;
    final Chapter chapter = _chapters[_chapterIndex.clamp(0, _chapters.length - 1)];
    final PageSpan page = _pages[_pageIndex.clamp(0, _pages.length - 1)];
    unawaited(
      _progressRepository
          .save(
            ReadingProgress(
              bookId: widget.bookId,
              chapterIndex: chapter.index,
              charOffset: chapter.startOffset + page.startOffset,
              updatedAt: DateTime.now().toUtc(),
              deviceId: _deviceId,
              pageIndex: _pageIndex,
            ),
          )
          .catchError((Object _) {}),
    );
  }

  void _flip(int delta) {
    if (_pages.isEmpty || _chapterTurning) return;
    if (delta < 0 && _pageIndex == 0) {
      unawaited(_turnChapter(-1));
      return;
    }
    if (delta > 0 && _pageIndex >= _pages.length - 1) {
      unawaited(_turnChapter(1));
      return;
    }
    final int target = _pageIndex + delta;
    if (target < 0 || target >= _pages.length) return;
    final String turn = ref.read(readerSettingsControllerProvider).pageTurnId;
    if (turn == 'cover') {
      // Cover mode has no PageView scrolling of its own, so a tap runs the same
      // slide-out the drag would have produced.
      _coverPreview = delta;
      setState(() {});
      _snapCover(delta > 0 ? -_lastWidth : _lastWidth, onDone: () => _commitCoverPage(target));
      return;
    }
    final bool animated = turn == 'slide';
    if (animated) {
      unawaited(
        _pageController.animateToPage(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      _pageController.jumpToPage(target);
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.position;
    if (_pointers.length == 2) {
      _pinchStartSpan = _currentSpan();
      _pinchStartFontSize = ref.read(readerSettingsControllerProvider).fontSize;
    } else if (_pointers.length > 2) {
      // Three fingers is a palm or a slip; stop treating it as a pinch.
      _pinchStartSpan = null;
      _pinchStartFontSize = null;
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.position;
    final double? startSpan = _pinchStartSpan;
    final double? startSize = _pinchStartFontSize;
    if (startSpan == null || startSize == null || _pointers.length != 2) return;
    final double size = pinchFontSize(
      startSize: startSize,
      startSpan: startSpan,
      span: _currentSpan(),
    );
    if (size == ref.read(readerSettingsControllerProvider).fontSize) return;
    // Rounding inside pinchFontSize keeps this to at most one re-pagination per
    // whole point size, which is what the slider does too.
    ref.read(readerSettingsControllerProvider.notifier).setFontSize(size);
  }

  void _handlePointerEnd(int pointer) {
    _pointers.remove(pointer);
    if (_pointers.length < 2) {
      _pinchStartSpan = null;
      _pinchStartFontSize = null;
    }
  }

  /// Distance between the first two live pointers, or 0 when there are fewer.
  double _currentSpan() {
    if (_pointers.length < 2) return 0;
    final List<Offset> positions = _pointers.values.take(2).toList(growable: false);
    return (positions[0] - positions[1]).distance;
  }

  /// How far the current page has slid aside in cover mode, in pixels.
  ///
  /// A notifier rather than state: a drag updates it every frame and only the
  /// transform above the page should rebuild, not the text itself.
  final ValueNotifier<double> _coverOffset = ValueNotifier<double>(0);

  /// Page previewed under the one being dragged: +1 for the next, -1 previous.
  int _coverPreview = 0;

  /// Content width of the last layout pass, needed when a tap animates a turn.
  double _lastWidth = 0;

  /// Inputs of the last layout pass, so a chapter boundary can lay out the
  /// neighbour chapter the same way before turning into it.
  LayoutSpec? _lastSpec;
  double _lastContentWidth = 0;
  double _lastContentHeight = 0;
  double _lastHorizontalPadding = 0;
  BoxConstraints _lastConstraints = const BoxConstraints();

  /// Tweens [_coverOffset] so a released drag settles instead of snapping.
  AnimationController? _coverSnap;
  VoidCallback? _snapListener;

  int _coverNeighbourIndex() {
    if (_coverPreview == 0) return _pageIndex;
    return (_pageIndex + _coverPreview).clamp(0, math.max(0, _pages.length - 1));
  }

  void _startCoverDrag() {
    if (_chapterTurning) return;
    _coverSnap?.stop();
  }

  void _updateCoverDrag(double delta, double width) {
    if (_chapterTurning) return;
    final double next = (_coverOffset.value + delta).clamp(-width, width);
    _coverOffset.value = next;
    final int preview = next == 0 ? 0 : (next < 0 ? 1 : -1);
    if (preview != _coverPreview) {
      setState(() => _coverPreview = preview);
    }
  }

  void _endCoverDrag(double velocity, double width) {
    final double offset = _coverOffset.value;
    final int preview = _coverPreview;
    final bool commit = offset.abs() > width * 0.25 || velocity.abs() > 700;
    if (!commit || preview == 0) {
      _snapCover(0);
      return;
    }
    final int target = _pageIndex + preview;
    if (target < 0 || target >= _pages.length) {
      // The page list ends at the chapter boundary, so finish the gesture and
      // let the normal chapter switch take over instead of dragging in a blank.
      _snapCover(0, onDone: () => _flip(preview));
      return;
    }
    _snapCover(preview > 0 ? -width : width, onDone: () => _commitCoverPage(target));
  }

  /// Jumps to [target] and keeps the page counter in step.
  ///
  /// `jumpToPage` alone can leave `onPageChanged` unfired in cover mode, which
  /// would leave the indicator and the saved offset one page behind.
  void _commitCoverPage(int target) {
    _pageController.jumpToPage(target);
    _coverOffset.value = 0;
    setState(() => _coverPreview = 0);
    if (_pageIndex != target) _onPageChanged(target);
  }

  /// Animates the cover offset to [target], then runs [onDone].
  void _snapCover(double target, {VoidCallback? onDone}) {
    final AnimationController controller = _ensureCoverSnap();
    controller.stop();
    final double from = _coverOffset.value;
    final VoidCallback? previous = _snapListener;
    if (previous != null) controller.removeListener(previous);
    void tick() {
      _coverOffset.value = from + (target - from) * Curves.easeOutCubic.transform(controller.value);
    }

    _snapListener = tick;
    controller.addListener(tick);
    unawaited(
      controller.forward(from: 0).whenComplete(() {
        controller.removeListener(tick);
        _snapListener = null;
        if (!mounted) return;
        _coverOffset.value = target;
        if (target == 0 && _coverPreview != 0) {
          setState(() => _coverPreview = 0);
        }
        onDone?.call();
      }),
    );
  }

  AnimationController _ensureCoverSnap() {
    return _coverSnap ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
  }

  /// Captures what is needed to draw the page currently on screen.
  _PageSnapshot _snapshotOfCurrentPage(LayoutSpec spec) {
    final int index = _chapterIndex.clamp(0, math.max(0, _chapters.length - 1));
    final Chapter chapter = _chapters[index];
    return _PageSnapshot(
      chapterIndex: index,
      chapterTitle: chapter.title,
      pages: _pages,
      pageIndex: _pageIndex.clamp(0, math.max(0, _pages.length - 1)),
      text: _fullText,
      start: chapter.startOffset.clamp(0, _fullText.length),
      end: chapter.endOffset.clamp(0, _fullText.length),
      spec: spec,
      horizontalPadding: _lastHorizontalPadding,
      constraints: _lastConstraints,
    );
  }

  /// Turns to the previous (-1) or next (+1) chapter with the same animation
  /// the in-chapter page turn uses.
  ///
  /// The neighbour chapter is laid out first (usually already in the
  /// `page_layouts` cache after [_schedulePrefetch]) and then two snapshots are
  /// slid past each other. The old page stays on screen during the await, so a
  /// boundary turn never flashes a spinner or empties the page.
  Future<void> _turnChapter(int direction) async {
    if (_chapterTurning || _pages.isEmpty || _chapters.isEmpty) return;
    final int target = _chapterIndex + direction;
    if (target < 0 || target >= _chapters.length) return;
    final LayoutSpec? spec = _lastSpec;
    final double width = _lastContentWidth;
    final double height = _lastContentHeight;
    if (spec == null || width <= 0 || height <= 0) {
      _goToChapter(target);
      return;
    }
    final Chapter chapter = _chapters[target];
    final int fromChapter = _chapterIndex;
    final List<PageSpan> fromPages = _pages;
    final _PageSnapshot from = _snapshotOfCurrentPage(spec);
    final int start = chapter.startOffset.clamp(0, _fullText.length);
    final int end = chapter.endOffset.clamp(start, _fullText.length);
    final String chapterText = _fullText.substring(start, end);
    final double firstPageInset = readerHeadingHeight(chapter.title, spec, width);
    _chapterTurning = true;
    List<PageSpan> pages;
    try {
      pages = await _layout(
        chapter,
        chapterText,
        spec,
        width,
        height,
        firstPageInset: firstPageInset,
      );
    } on Object catch (error) {
      _chapterTurning = false;
      if (mounted) {
        ref.read(loggerProvider).debug('chapter turn layout failed: $error');
        _goToChapter(target);
      }
      return;
    }
    if (!mounted || _chapterIndex != fromChapter || !identical(_pages, fromPages)) {
      _chapterTurning = false;
      return;
    }
    if (pages.isEmpty) {
      _chapterTurning = false;
      _goToChapter(target);
      return;
    }
    final int pageIndex = direction > 0 ? 0 : pages.length - 1;
    final _PageSnapshot to = _PageSnapshot(
      chapterIndex: target,
      chapterTitle: chapter.title,
      pages: pages,
      pageIndex: pageIndex,
      text: _fullText,
      start: start,
      end: end,
      spec: spec,
      horizontalPadding: _lastHorizontalPadding,
      constraints: _lastConstraints,
    );
    final String mode = ref.read(readerSettingsControllerProvider).pageTurnId;
    final int cacheHash = pageCacheHash(
      spec,
      pageWidth: width,
      pageHeight: height,
      firstPageInset: firstPageInset,
    );
    if (mode == 'none') {
      _commitChapterTurn(to, spec, width, height, firstPageInset, cacheHash, chapter);
      return;
    }
    final AnimationController controller = _chapterTurnController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    controller.stop();
    final _ChapterTurn turn = _ChapterTurn(
      from: from,
      to: to,
      direction: direction,
      mode: mode,
      width: width,
      height: height,
    );
    setState(() => _chapterTurn = turn);
    try {
      await controller.forward(from: 0).orCancel;
    } on TickerCanceled {
      if (mounted && _chapterTurn == turn) {
        setState(() {
          _chapterTurn = null;
          _chapterTurning = false;
        });
      }
      return;
    }
    if (!mounted) return;
    if (_chapterTurn != turn) {
      _chapterTurning = false;
      return;
    }
    _commitChapterTurn(to, spec, width, height, firstPageInset, cacheHash, chapter);
  }

  /// Replaces the PageView controller so the new chapter's page list mounts
  /// directly at [initialPage]. Reusing the old controller keeps its page
  /// offset for one frame, which reads as a flash after a chapter turn.
  void _replacePageController(int initialPage) {
    final PageController previous = _pageController;
    _pageController = PageController(initialPage: initialPage);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      previous.dispose();
    });
  }

  void _commitChapterTurn(
    _PageSnapshot to,
    LayoutSpec spec,
    double width,
    double height,
    double firstPageInset,
    int cacheHash,
    Chapter chapter,
  ) {
    _chapterTurnController?.value = 1;
    _replacePageController(to.pageIndex);
    setState(() {
      _chapterIndex = to.chapterIndex;
      _pages = to.pages;
      _pageIndex = to.pageIndex;
      _layoutHash = cacheHash;
      _contentSize = Size(width, height);
      _cacheKey = '${chapter.index}|$cacheHash';
      _paginateError = null;
      _restoredOffset = -1;
      _paginating = false;
      _paginateToken++;
      _chapterTurn = null;
      _chapterTurning = false;
    });
    _saveProgress();
    _schedulePrefetch(chapterIndex: chapter.index, spec: spec, width: width, height: height);
  }

  /// Draws the outgoing and incoming pages of a chapter-boundary turn.
  Widget _buildChapterTurnOverlay(BuildContext context) {
    final _ChapterTurn? turn = _chapterTurn;
    final AnimationController? controller = _chapterTurnController;
    if (turn == null || controller == null) return const SizedBox.shrink();
    final Widget from = _renderPage(
      context: context,
      chapterIndex: turn.from.chapterIndex,
      chapterTitle: turn.from.chapterTitle,
      pages: turn.from.pages,
      pageIndex: turn.from.pageIndex,
      text: turn.from.text,
      start: turn.from.start,
      end: turn.from.end,
      spec: turn.from.spec,
      horizontalPadding: turn.from.horizontalPadding,
      constraints: turn.from.constraints,
      interactive: false,
    );
    final Widget to = _renderPage(
      context: context,
      chapterIndex: turn.to.chapterIndex,
      chapterTitle: turn.to.chapterTitle,
      pages: turn.to.pages,
      pageIndex: turn.to.pageIndex,
      text: turn.to.text,
      start: turn.to.start,
      end: turn.to.end,
      spec: turn.to.spec,
      horizontalPadding: turn.to.horizontalPadding,
      constraints: turn.to.constraints,
      interactive: false,
    );
    final double width = turn.width;
    final double height = turn.height;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: controller,
        builder: (BuildContext context, Widget? _) {
          final double t = Curves.easeOutCubic.transform(controller.value);
          if (turn.mode == 'cover') {
            final double dx = turn.direction > 0 ? -width * t : width * t;
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                to,
                Transform.translate(offset: Offset(dx, 0), child: from),
              ],
            );
          }
          final bool vertical = turn.mode == 'vertical';
          final double travel = vertical ? height : width;
          final double fromOffset = -turn.direction * travel * t;
          final double toOffset = turn.direction * travel * (1 - t);
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Transform.translate(
                offset: vertical ? Offset(0, fromOffset) : Offset(fromOffset, 0),
                child: from,
              ),
              Transform.translate(
                offset: vertical ? Offset(0, toOffset) : Offset(toOffset, 0),
                child: to,
              ),
            ],
          );
        },
      ),
    );
  }

  /// Body of one page: the shared style, selection, and (optionally) taps.
  Widget _pageContent({
    required BuildContext context,
    required int index,
    required String text,
    required int start,
    required int end,
    required LayoutSpec spec,
    required double horizontalPadding,
    required BoxConstraints constraints,
    required bool interactive,
  }) {
    final String chapterTitle = _chapters.isEmpty
        ? ''
        : _chapters[_chapterIndex.clamp(0, _chapters.length - 1)].title;
    return _renderPage(
      context: context,
      chapterIndex: _chapterIndex,
      chapterTitle: chapterTitle,
      pages: _pages,
      pageIndex: index,
      text: text,
      start: start,
      end: end,
      spec: spec,
      horizontalPadding: horizontalPadding,
      constraints: constraints,
      interactive: interactive,
    );
  }

  /// Draws one page from explicit inputs.
  ///
  /// The cross-chapter transition draws the outgoing and incoming pages from
  /// snapshots, so this cannot read `_pages`/`_chapterIndex` directly: doing so
  /// would make the outgoing page flash to the new chapter mid-animation.
  Widget _renderPage({
    required BuildContext context,
    required int chapterIndex,
    required String chapterTitle,
    required List<PageSpan> pages,
    required int pageIndex,
    required String text,
    required int start,
    required int end,
    required LayoutSpec spec,
    required double horizontalPadding,
    required BoxConstraints constraints,
    required bool interactive,
  }) {
    final PageSpan page = pages[pageIndex];
    final int from = (start + page.startOffset).clamp(0, end);
    final int to = (start + page.endOffset).clamp(from, end);
    // `SelectionArea` inside competes for taps in the gesture arena, so taps are
    // read at the pointer level and anything past [_tapSlop] is treated as a
    // swipe.
    // Opaque: in cover mode this page slides across the one underneath, and a
    // transparent sheet would show both texts at once.
    final bool screenReader = SemanticsBinding.instance.semanticsEnabled;
    final String rawPage = text.substring(from, to);
    final String pageBody = rawPage.trim();
    // `trim()` moves the start, so highlighted offsets are rebased on it.
    final int bodyStart = from + (rawPage.length - rawPage.trimLeft().length);
    final List<Annotation> highlights = <Annotation>[
      for (final Annotation note
          in ref.watch(annotationsProvider(widget.bookId)).value ?? const <Annotation>[])
        if (note.highlighted && note.chapterIndex == chapterIndex) note,
    ];
    final Widget pageText = Text.rich(
      // Same style, alignment and squeezing the paginator measured with,
      // otherwise page breaks drift from the glyphs.
      _styledBody(pageBody, bodyStart, highlights, spec),
      style: readerTextStyle(spec),
      textAlign: readerTextAlign(spec),
    );
    final String heading = chapterTitle.trim();
    final Widget content = pageIndex == 0 && heading.isNotEmpty
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                heading,
                style: readerHeadingStyle(spec),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: readerHeadingGap(spec)),
              Expanded(child: pageText),
            ],
          )
        : pageText;
    final Widget body = ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        // Keep the first line below the status bar even though the chrome is
        // hidden: the page box is measured with the same insets, so the layout
        // and the drawing agree.
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          _topPaddingFor(MediaQuery.paddingOf(context)),
          horizontalPadding,
          _bottomPaddingFor(MediaQuery.paddingOf(context)),
        ),
        child: SizedBox.expand(
          // Long-press selects text and the platform menu offers copy; taps
          // still reach the Listener above. A screen reader gets the plain
          // text instead: `SelectionArea` answers its own double tap with the
          // selection toolbar, which would hide the reader menu from TalkBack.
          child: screenReader ? content : SelectionArea(child: content),
        ),
      ),
    );
    if (!interactive) return body;
    // Screen readers get one node per page with the page actions attached: the
    // three invisible tap zones below are useless to TalkBack on their own.
    final ModooLocalizations strings = context.l10n;
    final int pageNumber = pageIndex + 1;
    return Semantics(
      container: true,
      hint: strings.readerGestureHint,
      label: strings.readerPageLabel(chapterTitle, pageNumber, pages.length),
      onTap: _toggleChrome,
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        CustomSemanticsAction(label: strings.previousPage): () => _flip(-1),
        CustomSemanticsAction(label: strings.nextPage): () => _flip(1),
      },
      child: Listener(
        onPointerDown: (PointerDownEvent event) => _tapOrigin = event.localPosition,
        onPointerUp: (PointerUpEvent event) {
          final Offset? origin = _tapOrigin;
          _tapOrigin = null;
          if (origin == null) return;
          // With a screen reader the semantic action already handled the tap;
          // running the zones too would toggle the chrome twice and cancel out.
          if (screenReader) return;
          if ((event.localPosition - origin).distance > _tapSlop) return;
          if (_chromeVisible) {
            _toggleChrome();
            return;
          }
          final double x = event.localPosition.dx;
          if (x < constraints.maxWidth * 0.3) {
            _flip(-1);
          } else if (x > constraints.maxWidth * 0.7) {
            _flip(1);
          } else {
            // Middle tap toggles the immersive chrome, like the reference reader.
            _toggleChrome();
          }
        },
        onPointerCancel: (PointerCancelEvent event) => _tapOrigin = null,
        child: body,
      ),
    );
  }

  String _excerptOf(String pageText) {
    final String collapsed = pageText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.length <= 60) return collapsed;
    return '${collapsed.substring(0, 60)}…';
  }

  Future<void> _addBookmark() async {
    if (_chapters.isEmpty || _pages.isEmpty) return;
    final Chapter chapter = _chapters[_chapterIndex.clamp(0, _chapters.length - 1)];
    final PageSpan page = _pages[_pageIndex.clamp(0, _pages.length - 1)];
    final int from = (chapter.startOffset + page.startOffset).clamp(0, _fullText.length);
    final int to = (chapter.startOffset + page.endOffset).clamp(from, _fullText.length);
    final String excerpt = _excerptOf(_fullText.substring(from, to));
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final ModooLocalizations strings = context.l10n;

    final String? note = await _askBookmarkNote(context, excerpt);
    if (note == null || !mounted) return;
    await ref
        .read(bookmarkRepositoryProvider)
        .add(
          Bookmark(
            id: 0,
            bookId: widget.bookId,
            chapterIndex: chapter.index,
            charOffset: page.startOffset,
            excerpt: excerpt,
            note: note.isEmpty ? null : note,
            createdAt: DateTime.now().toUtc(),
          ),
        );
    messenger.showSnackBar(SnackBar(content: Text(strings.bookmarkAdded)));
  }

  Future<String?> _askBookmarkNote(BuildContext context, String excerpt) => showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => _BookmarkNoteDialog(excerpt: excerpt),
  );

  /// Paragraphs of the current page, with their offsets inside the chapter.
  List<({int start, int end, String text})> _pageParagraphs() {
    if (_pages.isEmpty || _chapters.isEmpty) return const <({int start, int end, String text})>[];
    final Chapter chapter = _chapters[_chapterIndex.clamp(0, _chapters.length - 1)];
    final PageSpan page = _pages[_pageIndex.clamp(0, _pages.length - 1)];
    final int base = chapter.startOffset + page.startOffset;
    final int stop = (chapter.startOffset + page.endOffset).clamp(base, _fullText.length);
    if (base >= stop) return const <({int start, int end, String text})>[];

    final List<({int start, int end, String text})> paragraphs =
        <({int start, int end, String text})>[];
    final String slice = _fullText.substring(base, stop);
    int cursor = 0;
    for (final String line in slice.split('\n')) {
      final String trimmed = line.trim();
      if (trimmed.isNotEmpty) {
        paragraphs.add((start: base + cursor, end: base + cursor + line.length, text: trimmed));
      }
      cursor += line.length + 1;
    }
    return paragraphs;
  }

  /// Toggles the underline for one paragraph.
  ///
  /// The unique key is `(bookId, chapterIndex, startOffset)`, so a paragraph has
  /// at most one row: underlining an unmarked paragraph inserts one, and
  /// underlining a paragraph that already carries a remark flips the flag
  /// instead of creating a second row.
  Future<void> _toggleHighlight({
    required int start,
    required int end,
    required String excerpt,
    Annotation? existing,
  }) async {
    final AnnotationRepository repository = ref.read(annotationRepositoryProvider);
    if (existing == null) {
      await repository.add(
        Annotation(
          id: 0,
          bookId: widget.bookId,
          chapterIndex: _chapterIndex,
          startOffset: start,
          endOffset: end,
          excerpt: excerpt,
          body: '',
          createdAt: DateTime.now().toUtc(),
          highlighted: true,
        ),
      );
      return;
    }
    // A bare underline has nothing else to keep, so switching it off deletes it.
    if (existing.body.isEmpty && existing.highlighted) {
      await repository.delete(existing.id);
      return;
    }
    await repository.add(existing.copyWith(highlighted: !existing.highlighted));
  }

  /// Splits the page into runs so underlined paragraphs get a tinted background.  ///
  /// A [TextSpan] tree is used instead of a [WidgetSpan] per paragraph because
  /// spans keep the glyph run identical to what the paginator measured.
  /// Page body with highlights and squeezed punctuation folded into one tree.
  ///
  /// Both toggles change the advance of individual characters, so they have to
  /// be expressed as spans and given to the paginator as well; styling the
  /// text only at draw time would make pages drift.
  TextSpan _styledBody(String body, int bodyStart, List<Annotation> highlights, LayoutSpec spec) {
    final TextStyle base = readerTextStyle(spec);
    final Color tint = Theme.of(context).colorScheme.primary.withValues(alpha: 0.16);
    final bool squeeze = specSqueezesPunctuation(spec);
    bool highlightedAt(int index) {
      final int at = bodyStart + index;
      return highlights.any((Annotation note) => at >= note.startOffset && at < note.endOffset);
    }

    final List<InlineSpan> spans = <InlineSpan>[];
    int index = 0;
    while (index < body.length) {
      final bool marked = highlightedAt(index);
      final bool squeezed = squeeze && isSqueezable(body[index]);
      int end = index + 1;
      while (end < body.length &&
          highlightedAt(end) == marked &&
          (squeeze && isSqueezable(body[end])) == squeezed) {
        end++;
      }
      spans.add(
        TextSpan(
          text: body.substring(index, end),
          style: marked || squeezed
              ? base.copyWith(
                  backgroundColor: marked ? tint : null,
                  letterSpacing: squeezed ? (base.letterSpacing ?? 0) - spec.fontSize * 0.5 : null,
                )
              : null,
        ),
      );
      index = end;
    }
    return TextSpan(children: spans);
  }

  Future<void> _writeAnnotation({
    required int start,
    required int end,
    required String excerpt,
    Annotation? existing,
  }) async {
    final String? body = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => _AnnotationDialog(
        title: existing == null ? context.l10n.annotationsTitle : context.l10n.editAnnotation,
        excerpt: excerpt,
        initial: existing?.body ?? '',
      ),
    );
    if (body == null || body.isEmpty || !mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String saved = context.l10n.annotationSaved;
    await ref
        .read(annotationRepositoryProvider)
        .add(
          Annotation(
            id: existing?.id ?? 0,
            bookId: widget.bookId,
            chapterIndex: _chapterIndex,
            startOffset: start,
            endOffset: end,
            excerpt: excerpt,
            body: body,
            createdAt: DateTime.now().toUtc(),
          ),
        );
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(saved)));
  }

  void _openPageAnnotations() {
    final List<({int start, int end, String text})> paragraphs = _pageParagraphs();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) {
            final List<Annotation> notes =
                ref.watch(annotationsProvider(widget.bookId)).value ?? const <Annotation>[];
            final Map<int, Annotation> byStart = <int, Annotation>{
              for (final Annotation note in notes)
                if (note.chapterIndex == _chapterIndex) note.startOffset: note,
            };
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text(
                        context.l10n.annotationsThisPage,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: paragraphs.length,
                        itemBuilder: (BuildContext context, int index) {
                          final ({int start, int end, String text}) paragraph = paragraphs[index];
                          final Annotation? note = byStart[paragraph.start];
                          return ListTile(
                            title: Text(
                              paragraph.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            subtitle: note == null
                                ? Text(context.l10n.annotationHint)
                                : Text(
                                    note.body.isEmpty
                                        ? context.l10n.annotationHint
                                        : '${note.body} · ${context.l10n.editAnnotation}',
                                  ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                IconButton(
                                  tooltip: context.l10n.highlightParagraph,
                                  icon: Icon(
                                    (note?.highlighted ?? false)
                                        ? Icons.format_color_fill
                                        : Icons.format_color_fill_outlined,
                                  ),
                                  color: (note?.highlighted ?? false)
                                      ? Theme.of(context).colorScheme.primary
                                      : null,
                                  onPressed: () => unawaited(
                                    _toggleHighlight(
                                      start: paragraph.start,
                                      end: paragraph.end,
                                      excerpt: paragraph.text,
                                      existing: note,
                                    ),
                                  ),
                                ),
                                Icon(
                                  note == null ? Icons.edit_note : Icons.mode_comment,
                                  color: note == null
                                      ? null
                                      : Theme.of(context).colorScheme.primary,
                                ),
                              ],
                            ),
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              unawaited(
                                _writeAnnotation(
                                  start: paragraph.start,
                                  end: paragraph.end,
                                  excerpt: paragraph.text,
                                  existing: note,
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openAnnotations() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) {
            final AsyncValue<List<Annotation>> notes = ref.watch(
              annotationsProvider(widget.bookId),
            );
            final List<Bookmark> marks =
                ref.watch(bookmarksProvider(widget.bookId)).value ?? const <Bookmark>[];
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              context.l10n.annotationsTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.exportNotes,
                            icon: const Icon(Icons.ios_share),
                            onPressed: (notes.value?.isEmpty ?? true) && marks.isEmpty
                                ? null
                                : () => unawaited(
                                    _exportNotes(
                                      context,
                                      notes.value ?? const <Annotation>[],
                                      marks,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: notes.when(
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (Object error, StackTrace _) =>
                            Center(child: Text(context.l10n.errorGeneric)),
                        data: (List<Annotation> items) {
                          if (items.isEmpty) {
                            return Center(child: Text(context.l10n.noAnnotations));
                          }
                          return ListView.builder(
                            itemCount: items.length,
                            itemBuilder: (BuildContext context, int index) {
                              final Annotation note = items[index];
                              final String chapterTitle =
                                  _chapterAt(note.chapterIndex)?.title ?? '';
                              return ListTile(
                                leading: const Icon(Icons.mode_comment_outlined),
                                title: Text(
                                  note.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '$chapterTitle · ${note.excerpt}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  tooltip: context.l10n.delete,
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => unawaited(
                                    ref.read(annotationRepositoryProvider).delete(note.id),
                                  ),
                                ),
                                onTap: () {
                                  Navigator.of(sheetContext).pop();
                                  _jumpTo(note.chapterIndex, note.startOffset);
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _exportNotes(
    BuildContext context,
    List<Annotation> notes,
    List<Bookmark> marks,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final ModooLocalizations strings = context.l10n;
    final String title = ref.watch(bookByIdProvider(widget.bookId)).value?.title ?? '';
    final String markdown = buildNotesMarkdown(
      bookTitle: title,
      annotations: notes,
      bookmarks: marks,
      chapterTitle: (int index) => _chapterAt(index)?.title ?? '',
    );
    final String safeTitle = title.isEmpty ? 'notes' : title;
    final String? path = await FilePicker.saveFile(
      dialogTitle: strings.exportNotes,
      fileName: '$safeTitle-批注.md',
      bytes: Uint8List.fromList(utf8.encode(markdown)),
    );
    if (path == null) return;
    messenger.showSnackBar(SnackBar(content: Text(strings.notesExported(path))));
  }

  void _openBookmarks() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) {
            final AsyncValue<List<Bookmark>> bookmarks = ref.watch(
              bookmarksProvider(widget.bookId),
            );
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text(
                        context.l10n.bookmarksTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Expanded(
                      child: bookmarks.when(
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (Object error, StackTrace _) =>
                            Center(child: Text(context.l10n.errorGeneric)),
                        data: (List<Bookmark> items) {
                          if (items.isEmpty) {
                            return Center(child: Text(context.l10n.noBookmarks));
                          }
                          return ListView.builder(
                            itemCount: items.length,
                            itemBuilder: (BuildContext context, int index) {
                              final Bookmark bookmark = items[index];
                              final String chapterTitle =
                                  _chapterAt(bookmark.chapterIndex)?.title ?? '';
                              final String? note = bookmark.note;
                              return ListTile(
                                leading: const Icon(Icons.bookmark_outline),
                                title: Text(
                                  bookmark.excerpt,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  note == null || note.isEmpty
                                      ? chapterTitle
                                      : '$chapterTitle · $note',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  tooltip: context.l10n.delete,
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => unawaited(
                                    ref.read(bookmarkRepositoryProvider).delete(bookmark.id),
                                  ),
                                ),
                                onTap: () {
                                  Navigator.of(sheetContext).pop();
                                  _jumpTo(bookmark.chapterIndex, bookmark.charOffset);
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openSearch() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return _SearchSheet(
          bookText: _fullText,
          chapters: _chapters,
          onSelected: (int chapterIndex, int charOffset) {
            Navigator.of(sheetContext).pop();
            _jumpTo(chapterIndex, charOffset);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Chapter>> chapters = ref.watch(chaptersProvider(widget.bookId));
    final AsyncValue<String> text = ref.watch(bookTextProvider(widget.bookId));
    final ReaderSettings settings = ref.watch(readerSettingsControllerProvider);
    final String bookTitle = ref.watch(bookByIdProvider(widget.bookId)).value?.title ?? '';

    // Follow the sentence being spoken, and roll into the next chapter when the
    // current one ends.
    ref.listen<TtsState>(ttsControllerProvider, (TtsState? previous, TtsState next) {
      if (!next.playing) {
        if (previous != null && previous.playing && !next.paused) _continueListening();
        return;
      }
      if (previous?.segmentStart == next.segmentStart) return;
      _followSpeech(next);
    });

    if (chapters.hasValue) {
      _chapters = chapters.requireValue;
      if (_restored && _chapters.isNotEmpty && _chapterIndex >= _chapters.length) {
        _chapterIndex = _chapters.length - 1;
      }
    }

    final Widget body;
    if (chapters.hasError) {
      body = _buildError('${chapters.error}');
    } else if (text.hasError) {
      body = _buildError('${text.error}');
    } else if (chapters.hasValue && text.hasValue) {
      body = _buildPagedBody(context, chapters.requireValue, text.requireValue, settings);
    } else {
      body = const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      key: _scaffoldKey,
      // The table of contents slides in from the left, the way the reference
      // reader opens it; the bottom sheet was too shallow for long books.
      drawer: _chapters.isEmpty
          ? null
          : _TocDrawer(
              chapters: _chapters,
              currentIndex: _chapterIndex,
              bookTitle: bookTitle,
              onSelected: (int index) {
                Navigator.of(context).pop();
                _goToChapter(index);
              },
            ),
      body: Stack(
        // Everything lives in positioned children: with a loose Stack the body
        // would be laid out against the top bar's height instead of the screen.
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(child: body),
          // Immersive chrome: hidden until the reader taps the middle.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 180),
              offset: _chromeVisible ? Offset.zero : const Offset(0, -1),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _chromeVisible ? 1 : 0,
                child: IgnorePointer(ignoring: !_chromeVisible, child: _buildTopBar(context)),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 180),
              offset: _chromeVisible ? Offset.zero : const Offset(0, 1),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _chromeVisible ? 1 : 0,
                child: IgnorePointer(
                  ignoring: !_chromeVisible,
                  child: _chapters.isEmpty
                      ? const SizedBox.shrink()
                      : _buildReaderBottomBar(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double progress = _readingProgress();
    return SafeArea(
      bottom: false,
      child: Container(
        color: theme.scaffoldBackgroundColor,
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
        child: Row(
          children: <Widget>[
            IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    _currentChapterTitle(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    '${_pageCounter()} · ${_percentLabel(progress)}',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: context.l10n.searchTitle,
              onPressed: _fullText.isEmpty ? null : _openSearch,
              icon: const Icon(Icons.search),
            ),
            PopupMenuButton<void>(
              tooltip: context.l10n.moreActions,
              itemBuilder: (BuildContext context) => <PopupMenuEntry<void>>[
                PopupMenuItem<void>(
                  enabled: _pages.isNotEmpty,
                  onTap: () => unawaited(_addBookmark()),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bookmark_add_outlined),
                    title: Text(context.l10n.addBookmark),
                  ),
                ),
                PopupMenuItem<void>(
                  onTap: _openBookmarks,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bookmarks_outlined),
                    title: Text(context.l10n.bookmarksTitle),
                  ),
                ),
                PopupMenuItem<void>(
                  enabled: _pages.isNotEmpty,
                  onTap: _openPageAnnotations,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.mode_comment_outlined),
                    title: Text(context.l10n.annotationsThisPage),
                  ),
                ),
                PopupMenuItem<void>(
                  onTap: _openAnnotations,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.notes_outlined),
                    title: Text(context.l10n.annotationsTitle),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Progress through the whole book, in `0..1`.
  ///
  /// Reports where the reader has *reached*, not how much of the page is
  /// behind them: the first page of the book is 0%, every page turn moves the
  /// bar by that page's share of the text, and the last page is pinned to 100%.
  ///
  /// Not `pageIndex / pageCount`: page counts hide the end of the book (the last
  /// chapter of a two chapter book used to stop at 50%), and a chapter laid out
  /// as a single page divided by one.
  double _readingProgress() {
    if (_chapters.isEmpty) {
      return 0;
    }
    final int bookLength = _fullText.isNotEmpty ? _fullText.length : _chapters.last.endOffset;
    if (bookLength <= 0) {
      return 0;
    }
    final int index = _chapterIndex.clamp(0, _chapters.length - 1);
    final Chapter chapter = _chapters[index];
    final bool lastChapter = index == _chapters.length - 1;
    // While a chapter is being laid out there is no page to point at, so the
    // chapter start is the honest answer — and it must not read 100%.
    if (_pages.isEmpty) {
      return bookProgress(absoluteOffset: chapter.startOffset, bookLength: bookLength);
    }
    final bool lastPage = _pageIndex >= _pages.length - 1;
    if (lastChapter && lastPage) {
      // The book ends inside this page; report it as finished.
      return 1;
    }
    final int within = _pages[_pageIndex.clamp(0, _pages.length - 1)].startOffset;
    return bookProgress(
      absoluteOffset: chapter.startOffset + within.clamp(0, chapter.length),
      bookLength: bookLength,
    );
  }

  void _toggleChrome() => setState(() => _chromeVisible = !_chromeVisible);

  String _currentChapterTitle(BuildContext context) {
    if (_chapters.isEmpty) return context.l10n.appName;
    return _chapters[_chapterIndex.clamp(0, _chapters.length - 1)].title;
  }

  /// Current page over the pages of the open chapter, or the whole-book page
  /// while the reader is scrubbing the progress bar.
  String _pageCounter() {
    if (_dragProgress != null) return _overallPageLabel();
    return _pages.isEmpty ? '0/0' : '${_pageIndex + 1}/${_pages.length}';
  }

  String _percentLabel(double progress) => '${(progress * 100).toStringAsFixed(2)}%';

  Widget _buildError(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );

  Widget _buildPagedBody(
    BuildContext context,
    List<Chapter> chapters,
    String text,
    ReaderSettings settings,
  ) {
    if (chapters.isEmpty) {
      return Center(child: Text(context.l10n.errorGeneric));
    }
    final Chapter chapter = chapters[_chapterIndex.clamp(0, chapters.length - 1)];
    _fullText = text;
    final int start = chapter.startOffset.clamp(0, text.length);
    final int end = chapter.endOffset.clamp(start, text.length);
    final String chapterText = text.substring(start, end);
    final LayoutSpec spec = _spec(settings);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double horizontalPadding = settings.horizontalPadding;
        _lastWidth = constraints.maxWidth;
        final double width = math.max(80, constraints.maxWidth - horizontalPadding * 2);
        final EdgeInsets insets = MediaQuery.paddingOf(context);
        final double topInset = _topPaddingFor(insets);
        final double bottomInset = _bottomPaddingFor(insets);
        final double height = math.max(80, constraints.maxHeight - topInset - bottomInset);
        _lastSpec = spec;
        _lastContentWidth = width;
        _lastContentHeight = height;
        _lastHorizontalPadding = horizontalPadding;
        _lastConstraints = constraints;
        final int pageCountKey = pageCacheHash(spec, pageWidth: width, pageHeight: height);
        if (pageCountKey != _pageCountKey) {
          WidgetsBinding.instance.addPostFrameCallback((Duration _) {
            if (!mounted) return;
            _ensurePageCounts(pageCountKey, spec, width, height);
          });
        }
        final double firstPageInset = readerHeadingHeight(chapter.title, spec, width);
        final bool stale =
            _pages.isEmpty ||
            _layoutHash !=
                pageCacheHash(
                  spec,
                  pageWidth: width,
                  pageHeight: height,
                  firstPageInset: firstPageInset,
                ) ||
            _contentSize != Size(width, height);
        // Measuring has side effects (cache writes, setState), so it must not
        // run inside the layout/build phase: schedule it for after the frame.
        if (stale && !_paginating && !_paginateScheduled && _restored) {
          _paginateScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((Duration _) {
            _paginateScheduled = false;
            if (!mounted) return;
            unawaited(
              _paginate(
                chapter: chapter,
                chapterText: chapterText,
                spec: spec,
                width: width,
                height: height,
                firstPageInset: firstPageInset,
              ),
            );
          });
        }
        if (_pages.isEmpty) {
          if (_paginateError != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(context.l10n.errorGeneric, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => setState(() {
                        _cacheKey = '';
                        _paginateError = null;
                      }),
                      child: Text(context.l10n.retry),
                    ),
                  ],
                ),
              ),
            );
          }
          return const Center(child: CircularProgressIndicator());
        }
        if (_pages.isEmpty && !_paginating) {
          // Nothing to draw and nothing in flight: the chapter has no text.
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(context.l10n.readerEmptyChapter, textAlign: TextAlign.center),
            ),
          );
        }
        final Axis axis = _axisFor(settings.pageTurnId);
        final bool cover = settings.pageTurnId == 'cover';
        final Widget pager = PageView.builder(
          // Re-create the pager per chapter: a fresh PageView state mounts the
          // new controller directly at its initialPage instead of restoring the
          // previous chapter's scroll offset for one frame.
          key: ValueKey<String>('${settings.pageTurnId}:$_chapterIndex'),
          scrollDirection: axis,
          physics: cover ? const NeverScrollableScrollPhysics() : null,
          controller: _pageController,
          itemCount: _pages.length,
          onPageChanged: _onPageChanged,
          itemBuilder: (BuildContext context, int index) => _pageContent(
            context: context,
            index: index,
            text: text,
            start: start,
            end: end,
            spec: spec,
            horizontalPadding: horizontalPadding,
            constraints: constraints,
            interactive: true,
          ),
        );

        final Widget paged = Listener(
          // Pinch is observed above the PageView: when two fingers land on
          // different pages the per-page listeners would only see one each.
          onPointerDown: _handlePointerDown,
          onPointerMove: _handlePointerMove,
          onPointerUp: (PointerUpEvent event) => _handlePointerEnd(event.pointer),
          onPointerCancel: (PointerCancelEvent event) => _handlePointerEnd(event.pointer),
          child: cover
              ? ValueListenableBuilder<double>(
                  valueListenable: _coverOffset,
                  builder: (BuildContext context, double offset, Widget? child) =>
                      Transform.translate(offset: Offset(offset, 0), child: child),
                  child: pager,
                )
              : pager,
        );

        return Stack(
          children: <Widget>[
            if (cover)
              // The page being uncovered: it sits still while the current one
              // slides away, which is what makes the effect read as a card
              // being pulled off the stack instead of two pages swapping.
              IgnorePointer(
                child: ValueListenableBuilder<double>(
                  valueListenable: _coverOffset,
                  builder: (BuildContext context, double offset, Widget? child) {
                    if (offset == 0) return const SizedBox.shrink();
                    return child!;
                  },
                  child: _pageContent(
                    context: context,
                    index: _coverNeighbourIndex(),
                    text: text,
                    start: start,
                    end: end,
                    spec: spec,
                    horizontalPadding: horizontalPadding,
                    constraints: constraints,
                    interactive: false,
                  ),
                ),
              ),
            if (cover)
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (DragStartDetails details) => _startCoverDrag(),
                onHorizontalDragUpdate: (DragUpdateDetails details) =>
                    _updateCoverDrag(details.primaryDelta ?? 0, constraints.maxWidth),
                onHorizontalDragEnd: (DragEndDetails details) =>
                    _endCoverDrag(details.primaryVelocity ?? 0, constraints.maxWidth),
                child: paged,
              )
            else
              paged,
            // Hidden while the chrome is up: the bottom bar covers this corner.
            IgnorePointer(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _chromeVisible ? 0 : 1,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12, bottom: 4),
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: Text(
                      '${_pageIndex + 1} / ${_pages.length}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
              ),
            ),
            if (_chapterTurn != null) Positioned.fill(child: _buildChapterTurnOverlay(context)),
          ],
        );
      },
    );
  }

  /// Bottom chrome: a scrubbable progress bar plus the four reader actions.
  Widget _buildReaderBottomBar(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double progress = _readingProgress();
    return Container(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Slider(
                      value: (_dragProgress ?? progress).clamp(0.0, 1.0),
                      onChangeStart: _onScrubStart,
                      onChanged: _onScrubChanged,
                      onChangeEnd: _onScrubEnd,
                    ),
                  ),
                  Text(
                    _dragProgress != null ? _overallPageLabel() : _percentLabel(progress),
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  _ChromeAction(
                    icon: Icons.menu_book_outlined,
                    label: context.l10n.tocTitle,
                    onTap: _openToc,
                  ),
                  _ChromeAction(
                    icon: Icons.headphones_outlined,
                    label: context.l10n.listen,
                    onTap: _openListen,
                  ),
                  _ChromeAction(
                    icon: Icons.nightlight_outlined,
                    label: context.l10n.settingsTheme,
                    onTap: _cycleTheme,
                  ),
                  _ChromeAction(
                    icon: Icons.text_fields,
                    label: context.l10n.readerSettings,
                    onTap: _openSettings,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Cycles paper → sepia → night → black, like the quick toggle in the
  /// reference reader.
  void _cycleTheme() {
    const List<AppThemeVariant> order = <AppThemeVariant>[
      AppThemeVariant.paper,
      AppThemeVariant.sepia,
      AppThemeVariant.night,
      AppThemeVariant.amoled,
    ];
    final AppThemeVariant current = ref.read(appThemeProvider);
    final int index = order.indexOf(current);
    final AppThemeVariant next = order[(index + 1) % order.length];
    ref.read(readerSettingsControllerProvider.notifier).setThemeId(next.name);
  }

  void _openToc() => _scaffoldKey.currentState?.openDrawer();

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) {
            final ReaderSettings settings = ref.watch(readerSettingsControllerProvider);
            final ReaderSettingsController controller = ref.read(
              readerSettingsControllerProvider.notifier,
            );
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.l10n.readerSettings,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Text('${context.l10n.readerFontSize}  ${settings.fontSize.round()}'),
                    Slider(
                      value: settings.fontSize,
                      min: 14,
                      max: 30,
                      divisions: 16,
                      onChanged: controller.setFontSize,
                    ),
                    Text(
                      '${context.l10n.readerLineHeight}  ${settings.lineHeight.toStringAsFixed(1)}',
                    ),
                    Slider(
                      value: settings.lineHeight,
                      min: 1.2,
                      max: 2.4,
                      divisions: 12,
                      onChanged: controller.setLineHeight,
                    ),
                    Text(
                      '${context.l10n.readerParagraphSpacing}  '
                      '${settings.paragraphSpacing.toStringAsFixed(1)}',
                    ),
                    Slider(
                      value: settings.paragraphSpacing,
                      min: 0,
                      max: 1.5,
                      divisions: 15,
                      onChanged: controller.setParagraphSpacing,
                    ),
                    Text('${context.l10n.readerMargin}  ${settings.horizontalPadding.round()}'),
                    Slider(
                      value: settings.horizontalPadding,
                      min: 8,
                      max: 40,
                      divisions: 16,
                      onChanged: controller.setHorizontalPadding,
                    ),
                    const SizedBox(height: 4),
                    Text(context.l10n.readerFont, style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: <ButtonSegment<String>>[
                        ButtonSegment<String>(
                          value: 'system',
                          label: Text(context.l10n.readerFontSystem),
                        ),
                        ButtonSegment<String>(
                          value: 'serif',
                          label: Text(context.l10n.readerFontSerif),
                        ),
                        ButtonSegment<String>(
                          value: 'monospace',
                          label: Text(context.l10n.readerFontMono),
                        ),
                      ],
                      selected: <String>{settings.fontFamilyId},
                      onSelectionChanged: (Set<String> selection) =>
                          controller.setFontFamilyId(selection.first),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.l10n.readerTextAlign,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: <ButtonSegment<String>>[
                        ButtonSegment<String>(
                          value: 'start',
                          label: Text(context.l10n.readerAlignStart),
                        ),
                        ButtonSegment<String>(
                          value: 'justify',
                          label: Text(context.l10n.readerAlignJustify),
                        ),
                      ],
                      selected: <String>{settings.textAlignId},
                      onSelectionChanged: (Set<String> selection) =>
                          controller.setTextAlignId(selection.first),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.punctuationSqueeze,
                      onChanged: (bool value) => controller.setPunctuationSqueeze(value),
                      title: Text(context.l10n.readerPunctuationSqueeze),
                      subtitle: Text(context.l10n.readerPunctuationSqueezeHint),
                    ),
                    const SizedBox(height: 12),
                    Text(context.l10n.settingsTheme, style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    // Background swatches, the way the reference reader offers
                    // its paper colours.
                    Row(
                      children: <Widget>[
                        for (final AppThemeVariant variant in AppThemeVariant.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: _ThemeSwatch(
                              variant: variant,
                              selected: settings.themeId == variant.name,
                              onTap: () => controller.setThemeId(variant.name),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.l10n.readerPageTurn,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: <ButtonSegment<String>>[
                        ButtonSegment<String>(
                          value: 'vertical',
                          label: Text(context.l10n.pageTurnVertical),
                        ),
                        ButtonSegment<String>(
                          value: 'slide',
                          label: Text(context.l10n.pageTurnHorizontal),
                        ),
                        ButtonSegment<String>(
                          value: 'cover',
                          label: Text(context.l10n.pageTurnCover),
                        ),
                        ButtonSegment<String>(
                          value: 'none',
                          label: Text(context.l10n.pageTurnNone),
                        ),
                      ],
                      selected: <String>{settings.pageTurnId},
                      onSelectionChanged: (Set<String> selection) =>
                          controller.setPageTurnId(selection.first),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// A round background swatch in the typography sheet.
class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({required this.variant, required this.selected, required this.onTap});

  final AppThemeVariant variant;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(variant);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.background,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Theme.of(context).colorScheme.primary : palette.divider,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: Text('A', style: TextStyle(color: palette.foreground, fontSize: 16)),
      ),
    );
  }
}

/// One labelled action in the reader's bottom chrome.
class _ChromeAction extends StatelessWidget {
  const _ChromeAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 22),
            const SizedBox(height: 2),
            Text(label, style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

/// Asks for an optional note before storing a bookmark.
///
/// The controller lives in this widget so it is disposed after the dialog
/// route has finished animating out; disposing it as soon as `showDialog`
/// returns trips Flutter's `_dependents.isEmpty` assertion.
class _BookmarkNoteDialog extends StatefulWidget {
  const _BookmarkNoteDialog({required this.excerpt});

  final String excerpt;

  @override
  State<_BookmarkNoteDialog> createState() => _BookmarkNoteDialogState();
}

class _BookmarkNoteDialogState extends State<_BookmarkNoteDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ModooLocalizations strings = context.l10n;
    return AlertDialog(
      title: Text(strings.addBookmark),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            widget.excerpt,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            decoration: InputDecoration(hintText: strings.bookmarkNoteHint),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(strings.cancel)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(strings.save),
        ),
      ],
    );
  }
}

/// Editor for a paragraph note.
///
/// Same controller-ownership rule as [_BookmarkNoteDialog]: the controller lives
/// in the state so it outlives the dialog's exit animation.
class _AnnotationDialog extends StatefulWidget {
  const _AnnotationDialog({required this.title, required this.excerpt, required this.initial});

  final String title;
  final String excerpt;
  final String initial;

  @override
  State<_AnnotationDialog> createState() => _AnnotationDialogState();
}

class _AnnotationDialogState extends State<_AnnotationDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection.collapsed(offset: widget.initial.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ModooLocalizations strings = context.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            widget.excerpt,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 6,
            decoration: InputDecoration(hintText: strings.annotationHint),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(strings.cancel)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(strings.save),
        ),
      ],
    );
  }
}

/// Full-text search over one book.
///
/// The scan itself is [searchBook] in `modoo_reader_engine` (pure Dart, literal
/// match); this widget only owns the query text and the result list.
/// Table of contents, sliding in from the left.
class _TocDrawer extends StatefulWidget {
  const _TocDrawer({
    required this.chapters,
    required this.currentIndex,
    required this.bookTitle,
    required this.onSelected,
  });

  final List<Chapter> chapters;
  final int currentIndex;
  final String bookTitle;
  final void Function(int index) onSelected;

  @override
  State<_TocDrawer> createState() => _TocDrawerState();
}

class _TocDrawerState extends State<_TocDrawer> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (widget.bookTitle.isNotEmpty)
                    Text(
                      widget.bookTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                  const SizedBox(height: 2),
                  Text(
                    context.l10n.chaptersCount(widget.chapters.length),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            Expanded(
              child: Scrollbar(
                controller: _controller,
                thumbVisibility: true,
                interactive: true,
                thickness: 8,
                radius: const Radius.circular(4),
                child: ListView.builder(
                  controller: _controller,
                  padding: const EdgeInsets.only(right: 12),
                  itemCount: widget.chapters.length,
                  itemBuilder: (BuildContext context, int index) {
                    final bool selected = index == widget.currentIndex;
                    return ListTile(
                      dense: true,
                      selected: selected,
                      selectedColor: theme.colorScheme.primary,
                      title: Text(
                        widget.chapters[index].title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => widget.onSelected(index),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchSheet extends StatefulWidget {
  const _SearchSheet({required this.bookText, required this.chapters, required this.onSelected});

  final String bookText;
  final List<Chapter> chapters;
  final void Function(int chapterIndex, int charOffset) onSelected;

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  final TextEditingController _query = TextEditingController();
  List<SearchHit> _hits = const <SearchHit>[];
  bool _searched = false;
  String _lastQuery = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _run(String value) {
    final String query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _hits = const <SearchHit>[];
        _searched = false;
        _lastQuery = '';
      });
      return;
    }
    final List<ChapterSpan> spans = widget.chapters
        .map(
          (Chapter chapter) => ChapterSpan(
            index: chapter.index,
            title: chapter.title,
            startOffset: chapter.startOffset,
            endOffset: chapter.endOffset,
          ),
        )
        .toList(growable: false);
    setState(() {
      _hits = searchBook(text: widget.bookText, chapters: spans, query: query);
      _searched = true;
      _lastQuery = query;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ModooLocalizations strings = context.l10n;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(
                controller: _query,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: strings.searchHint,
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: _run,
                onSubmitted: _run,
              ),
            ),
            if (_searched)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  _hits.isEmpty ? strings.searchNoResults : strings.searchResults(_hits.length),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: _hits.length,
                itemBuilder: (BuildContext context, int index) {
                  final SearchHit hit = _hits[index];
                  return ListTile(
                    dense: true,
                    title: _snippetText(hit, query: _lastQuery),
                    subtitle: Text(
                      '${hit.chapterTitle} · ${hit.charOffset + 1}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => widget.onSelected(hit.chapterIndex, hit.charOffset),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The snippet with the match emphasised, so a long result list can be
  /// scanned without reading every line.
  Widget _snippetText(SearchHit hit, {required String query}) {
    if (query.isEmpty) {
      return Text(hit.snippet, maxLines: 2, overflow: TextOverflow.ellipsis);
    }
    return Text.rich(
      snippetSpan(
        snippet: hit.snippet,
        matchStart: hit.snippetMatchStart,
        matchLength: hit.length,
        style: Theme.of(context).textTheme.bodyMedium,
        matchColor: Theme.of(context).colorScheme.primary,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Everything needed to draw one page without reading the live state.
///
/// The chapter-boundary turn renders both the outgoing and the incoming page
/// from snapshots; reading `_pages`/`_chapterIndex` directly would make the
/// outgoing page flash to the new chapter halfway through the animation.
final class _PageSnapshot {
  const _PageSnapshot({
    required this.chapterIndex,
    required this.chapterTitle,
    required this.pages,
    required this.pageIndex,
    required this.text,
    required this.start,
    required this.end,
    required this.spec,
    required this.horizontalPadding,
    required this.constraints,
  });

  final int chapterIndex;
  final String chapterTitle;
  final List<PageSpan> pages;
  final int pageIndex;
  final String text;
  final int start;
  final int end;
  final LayoutSpec spec;
  final double horizontalPadding;
  final BoxConstraints constraints;
}

/// A chapter-boundary turn in progress: two page snapshots plus the motion.
final class _ChapterTurn {
  const _ChapterTurn({
    required this.from,
    required this.to,
    required this.direction,
    required this.mode,
    required this.width,
    required this.height,
  });

  final _PageSnapshot from;
  final _PageSnapshot to;

  /// +1 when moving to the next chapter, -1 for the previous one.
  final int direction;

  /// `slide`, `cover` or `vertical`, matching [ReaderSettings.pageTurnId].
  final String mode;
  final double width;
  final double height;
}
