import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_reader/src/features/reader/speech_engine.dart';
import 'package:modoo_reader/src/features/reader/tts_controller.dart';

class _FakeSpeechEngine implements SpeechEngine {
  final List<String> spoken = <String>[];
  final List<String> languages = <String>[];
  final List<double> rates = <double>[];
  void Function()? _onDone;
  void Function(String message)? _onError;

  @override
  set onDone(void Function()? handler) => _onDone = handler;

  @override
  set onError(void Function(String message)? handler) => _onError = handler;

  bool get hasDoneHandler => _onDone != null;

  @override
  Future<void> configure({required String language}) async {
    languages.add(language);
  }

  @override
  Future<void> setRate(double multiplier) async {
    rates.add(multiplier);
  }

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}

  void complete() => _onDone?.call();

  void fail(String message) => _onError?.call(message);
}

class _FakeLibrary implements TtsLibrary {
  _FakeLibrary(this.bookText, this._chapters);

  final String bookText;
  final List<Chapter> _chapters;

  @override
  Future<String> text(int bookId) async => bookText;

  @override
  Future<List<Chapter>> chapters(int bookId) async => _chapters;
}

void main() {
  test('converts the reader multiplier to the platform speech rate', () {
    expect(flutterTtsRate(0.5), 0.25);
    expect(flutterTtsRate(1.0), 0.5);
    expect(flutterTtsRate(2.0), 1.0);
    expect(flutterTtsRate(0.1), 0.05);
    expect(flutterTtsRate(3.0), 1.0);
  });

  test('speaks sentence by sentence and rolls into the next chapter', () async {
    final _FakeSpeechEngine engine = _FakeSpeechEngine();
    final _FakeLibrary library = _FakeLibrary('一。二。三。', <Chapter>[
      const Chapter(
        id: 1,
        bookId: 1,
        index: 0,
        title: '第一章',
        startOffset: 0,
        endOffset: 4,
        wordCount: 4,
      ),
      const Chapter(
        id: 2,
        bookId: 1,
        index: 1,
        title: '第二章',
        startOffset: 4,
        endOffset: 6,
        wordCount: 2,
      ),
    ]);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        speechEngineProvider.overrideWithValue(engine),
        ttsLibraryProvider.overrideWithValue(library),
      ],
    );
    addTearDown(container.dispose);

    final TtsController controller = container.read(ttsControllerProvider.notifier);
    await controller.start(bookId: 1, chapterIndex: 0, from: 0);

    expect(container.read(ttsControllerProvider).playing, isTrue);
    expect(engine.spoken, <String>['一。']);
    expect(engine.languages, <String>['zh-CN']);

    engine.complete();
    await Future<void>.delayed(Duration.zero);
    expect(engine.spoken, <String>['一。', '二。']);

    engine.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    final TtsState state = container.read(ttsControllerProvider);
    expect(state.chapterIndex, 1);
    expect(state.playing, isTrue);
    expect(engine.spoken.last, '三。');

    engine.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(ttsControllerProvider).playing, isFalse);
  });

  test('pausing ignores a completion that races with it', () async {
    final _FakeSpeechEngine engine = _FakeSpeechEngine();
    final _FakeLibrary library = _FakeLibrary('一。二。', <Chapter>[
      const Chapter(
        id: 1,
        bookId: 1,
        index: 0,
        title: '第一章',
        startOffset: 0,
        endOffset: 4,
        wordCount: 4,
      ),
    ]);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        speechEngineProvider.overrideWithValue(engine),
        ttsLibraryProvider.overrideWithValue(library),
      ],
    );
    addTearDown(container.dispose);

    final TtsController controller = container.read(ttsControllerProvider.notifier);
    await controller.start(bookId: 1, chapterIndex: 0, from: 0);
    final List<String> before = List<String>.of(engine.spoken);

    await controller.pause();
    engine.complete();
    await Future<void>.delayed(Duration.zero);

    expect(container.read(ttsControllerProvider).paused, isTrue);
    expect(container.read(ttsControllerProvider).playing, isFalse);
    expect(engine.spoken, before);
    expect(engine.hasDoneHandler, isFalse);

    await controller.resume();
    expect(container.read(ttsControllerProvider).playing, isTrue);
    expect(engine.spoken.last, before.last);
  });
}
