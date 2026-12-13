import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_l10n/modoo_l10n.dart';

import 'tts_controller.dart';

/// Bottom sheet with playback controls for the current chapter.
///
/// Playback belongs to [TtsController] rather than this sheet: the sheet may be
/// dismissed while reading continues, and the reader keeps following the
/// sentence being spoken.
Future<void> showListenSheet(
  BuildContext context, {
  required String title,
  required String text,
  required int from,
  required int chapterIndex,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) =>
        _ListenSheet(title: title, text: text, from: from, chapterIndex: chapterIndex),
  );
}

class _ListenSheet extends ConsumerStatefulWidget {
  const _ListenSheet({
    required this.title,
    required this.text,
    required this.from,
    required this.chapterIndex,
  });

  final String title;
  final String text;
  final int from;
  final int chapterIndex;

  @override
  ConsumerState<_ListenSheet> createState() => _ListenSheetState();
}

class _ListenSheetState extends ConsumerState<_ListenSheet> {
  @override
  void initState() {
    super.initState();
    // Start after the first frame: `start()` awaits the platform engine and
    // must not run inside initState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final TtsState state = ref.read(ttsControllerProvider);
      if (state.playing) return;
      ref
          .read(ttsControllerProvider.notifier)
          .start(
            title: widget.title,
            text: widget.text,
            from: widget.from,
            chapterIndex: widget.chapterIndex,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final TtsState state = ref.watch(ttsControllerProvider);
    final ModooLocalizations strings = context.l10n;
    // The controller may have moved on to the next chapter since this sheet was
    // opened, so the header follows the controller rather than the arguments.
    final bool sameChapter = state.chapterIndex == widget.chapterIndex;
    final String title = state.title.isNotEmpty ? state.title : widget.title;
    final String spoken = sameChapter && state.segmentEnd > state.segmentStart
        ? widget.text.substring(
            state.segmentStart.clamp(0, widget.text.length),
            state.segmentEnd.clamp(0, widget.text.length),
          )
        : '';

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
              spoken.isEmpty ? strings.listenWaiting : spoken,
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
                  onPressed: () {
                    final TtsController controller = ref.read(ttsControllerProvider.notifier);
                    if (state.playing) {
                      controller.pause();
                    } else if (state.paused) {
                      controller.resume();
                    } else {
                      controller.start(
                        title: widget.title,
                        text: widget.text,
                        from: widget.from,
                        chapterIndex: widget.chapterIndex,
                      );
                    }
                  },
                  icon: Icon(state.playing ? Icons.pause : Icons.play_arrow),
                  label: Text(state.playing ? strings.listenPause : strings.listenPlay),
                ),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: strings.listenStop,
                  onPressed: () => ref.read(ttsControllerProvider.notifier).stop(),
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
                    value: state.rate,
                    min: 0.5,
                    max: 2,
                    divisions: 6,
                    label: state.rate.toStringAsFixed(1),
                    onChanged: (double value) =>
                        ref.read(ttsControllerProvider.notifier).setRate(value),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(state.rate.toStringAsFixed(1), textAlign: TextAlign.end),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kept out of the sheet so the reader can also start playback without opening
/// the sheet (for example from a future lock-screen control).
Future<void> startListening(
  WidgetRef ref, {
  required String title,
  required String text,
  required int from,
  required int chapterIndex,
}) {
  return ref
      .read(ttsControllerProvider.notifier)
      .start(title: title, text: text, from: from, chapterIndex: chapterIndex);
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
