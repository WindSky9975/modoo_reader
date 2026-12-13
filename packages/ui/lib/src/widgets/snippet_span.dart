import 'package:flutter/widgets.dart';

/// Builds the text of a search snippet with one range emphasised.
///
/// Kept here, not inside the search sheet, because the same span must be built
/// the same way wherever a snippet is shown (search results today, an in-page
/// find bar later), and because a span tree is far easier to assert in a widget
/// test than a screenshot.
///
/// [matchStart] and [matchLength] come from the engine
/// (`SearchHit.snippetMatchStart`), which already accounts for the trimming the
/// snippet went through. This function therefore never searches [snippet] for
/// the query again — re-finding would break as soon as the match starts with
/// whitespace or the query appears twice in the window.
TextSpan snippetSpan({
  required String snippet,
  required int matchStart,
  required int matchLength,
  TextStyle? style,
  Color? matchColor,
  FontWeight? matchWeight,
}) {
  final int start = matchStart.clamp(0, snippet.length);
  final int end = (start + matchLength).clamp(start, snippet.length);
  if (start >= end) {
    return TextSpan(text: snippet, style: style);
  }
  return TextSpan(
    style: style,
    children: <TextSpan>[
      if (start > 0) TextSpan(text: snippet.substring(0, start)),
      TextSpan(
        text: snippet.substring(start, end),
        style: TextStyle(color: matchColor, fontWeight: matchWeight ?? FontWeight.w600),
      ),
      if (end < snippet.length) TextSpan(text: snippet.substring(end)),
    ],
  );
}
