import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_l10n/modoo_l10n.dart';

import 'tts_controller.dart';

/// Bottom sheet with playback controls for the book being read.
///
/// Playback belongs to [TtsController] rather than this sheet: the sheet may be
/// dismissed while reading continues, and the reader keeps following the
/// sentence being spoken.
Future<void> showListenSheet(
  BuildContext context, {
  required int bookId,
  required String title,
  required int from,
  required int chapterIndex,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) =>
        _ListenSheet(bookId: bookId, title: title, from: from, chapterIndex: chapterIndex),
  );
}

class _ListenSheet extends ConsumerStatefulWidget {
  const _ListenSheet({
    required this.bookId,
    required this.title,
    required this.from,
    required this.chapterIndex,
  });

  final int bookId;
  final String title;
  final int from;
  final int chapterIndex;

  @override
  ConsumerState<_ListenSheet> createState() => _ListenSheetState();
}

class _ListenSheetState extends ConsumerState<_ListenSheet> {
  /// Rate being dragged in the sheet; the controller only hears the final
  /// value so dragging the rate slider does not restart the sentence on every
  /// tick.
  double? _dragRate;

  @override
  void initState() {
    super.initState();
    // Start after the first frame: `start()` awaits the platform engine and
    // must not run inside initState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_begin());
    });
  }

  Future<void> _begin() async {
    final TtsState current = ref.read(ttsControllerProvider);
    final TtsController controller = ref.read(ttsControllerProvider.notifier);
    if (current.bookId == widget.bookId && (current.playing || current.paused)) {
      return;
    }
    if (current.playing || current.paused) {
      await controller.stop();
    }
    await controller.start(
      bookId: widget.bookId,
      chapterIndex: widget.chapterIndex,
      from: widget.from,
    );
  }

  @override
  Widget build(BuildContext context) {
    final TtsState state = ref.watch(ttsControllerProvider);
    final ModooLocalizations strings = context.l10n;
    final bool sameBook = state.bookId == widget.bookId;
    // The controller may have moved on to the next chapter since this sheet was
    // opened, so the header follows the controller rather than the arguments.
    final String title = sameBook && state.title.isNotEmpty ? state.title : widget.title;
    final String spoken = sameBook ? state.segmentText : '';
    final String subtitle = spoken.isNotEmpty
        ? spoken
        : (state.loading ? strings.listenLoadingNext : strings.listenWaiting);
    final double displayRate = (_dragRate ?? state.rate).clamp(0.5, 2.0).toDouble();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.headphones_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              subtitle,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (state.message != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                strings.listenFailed(state.message!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed: state.loading
                      ? null
                      : () {
                          final TtsController controller = ref.read(ttsControllerProvider.notifier);
                          if (state.playing) {
                            unawaited(controller.pause());
                          } else if (sameBook && state.paused) {
                            unawaited(controller.resume());
                          } else {
                            unawaited(
                              controller.start(
                                bookId: widget.bookId,
                                chapterIndex: widget.chapterIndex,
                                from: widget.from,
                              ),
                            );
                          }
                        },
                  icon: Icon(state.playing ? Icons.pause : Icons.play_arrow),
                  label: Text(state.playing ? strings.listenPause : strings.listenPlay),
                ),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: strings.listenStop,
                  onPressed: () => unawaited(ref.read(ttsControllerProvider.notifier).stop()),
                  icon: const Icon(Icons.stop),
                ),
                const Spacer(),
                _SleepMenu(
                  sleepUntil: state.sleepUntil,
                  onSelected: (Duration? after) =>
                      ref.read(ttsControllerProvider.notifier).setSleepTimer(after),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Text(strings.listenRate),
                Expanded(
                  child: Slider(
                    value: displayRate,
                    min: 0.5,
                    max: 2,
                    divisions: 6,
                    label: displayRate.toStringAsFixed(1),
                    onChanged: (double value) => setState(() => _dragRate = value),
                    onChangeEnd: (double value) {
                      setState(() => _dragRate = null);
                      unawaited(ref.read(ttsControllerProvider.notifier).setRate(value));
                    },
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(displayRate.toStringAsFixed(1), textAlign: TextAlign.end),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Sleep timer picker. Shows the armed state on its face: a timer nobody can see
/// is indistinguishable from a bug when playback suddenly stops.
class _SleepMenu extends StatelessWidget {
  const _SleepMenu({required this.sleepUntil, required this.onSelected});

  final DateTime? sleepUntil;
  final ValueChanged<Duration?> onSelected;

  @override
  Widget build(BuildContext context) {
    final ModooLocalizations strings = context.l10n;
    final bool armed = sleepUntil != null;
    return PopupMenuButton<Duration?>(
      tooltip: strings.listenSleep,
      initialValue: null,
      onSelected: onSelected,
      itemBuilder: (BuildContext context) => <PopupMenuEntry<Duration?>>[
        PopupMenuItem<Duration?>(
          value: const Duration(minutes: 15),
          child: Text(strings.listenSleepMinutes(15)),
        ),
        PopupMenuItem<Duration?>(
          value: const Duration(minutes: 30),
          child: Text(strings.listenSleepMinutes(30)),
        ),
        PopupMenuItem<Duration?>(
          value: const Duration(minutes: 60),
          child: Text(strings.listenSleepMinutes(60)),
        ),
        if (armed) PopupMenuItem<Duration?>(value: null, child: Text(strings.listenSleepOff)),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            armed ? Icons.bedtime : Icons.bedtime_outlined,
            color: armed ? Theme.of(context).colorScheme.primary : null,
          ),
          if (armed) ...<Widget>[const SizedBox(width: 4), Text(strings.listenSleepArmed)],
        ],
      ),
    );
  }
}
