import 'dart:convert';

/// One paragraph note, in the shape that travels between devices.
///
/// Keyed by `title#chapter#startOffset` for the same reason bookmarks are: row
/// ids are per device, while a paragraph anchor on the same book file is not.
/// A note can also be a bare underline ([highlighted] with an empty [body]), so
/// the flag travels too.
final class AnnotationEntry {
  const AnnotationEntry({
    required this.title,
    required this.chapterIndex,
    required this.startOffset,
    required this.endOffset,
    required this.excerpt,
    required this.body,
    required this.highlighted,
    required this.updatedAt,
  });

  final String title;
  final int chapterIndex;
  final int startOffset;
  final int endOffset;
  final String excerpt;
  final String body;
  final bool highlighted;
  final DateTime updatedAt;

  String get key => '$title#$chapterIndex#$startOffset';

  Map<String, Object?> toJson() => <String, Object?>{
    'title': title,
    'chapterIndex': chapterIndex,
    'startOffset': startOffset,
    'endOffset': endOffset,
    'excerpt': excerpt,
    'body': body,
    'highlighted': highlighted,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  static AnnotationEntry fromJson(Map<String, Object?> json) => AnnotationEntry(
    title: json['title']! as String,
    chapterIndex: (json['chapterIndex']! as num).toInt(),
    startOffset: (json['startOffset']! as num).toInt(),
    endOffset: (json['endOffset'] as num?)?.toInt() ?? 0,
    excerpt: json['excerpt'] as String? ?? '',
    body: json['body'] as String? ?? '',
    highlighted: json['highlighted'] as bool? ?? false,
    updatedAt: DateTime.parse(json['updatedAt']! as String),
  );
}

/// One device's note file: `notes/<deviceId>.json`.
final class AnnotationDocument {
  const AnnotationDocument({
    required this.deviceId,
    required this.revision,
    required this.updatedAt,
    required this.entries,
  });

  final String deviceId;
  final int revision;
  final DateTime updatedAt;
  final Map<String, AnnotationEntry> entries;

  static const int formatVersion = 1;

  String encode() => const JsonEncoder.withIndent('  ').convert(<String, Object?>{
    'format': formatVersion,
    'deviceId': deviceId,
    'revision': revision,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'entries': <String, Object?>{
      for (final MapEntry<String, AnnotationEntry> entry in entries.entries)
        entry.key: entry.value.toJson(),
    },
  });

  static AnnotationDocument decode(String source) {
    final Map<String, Object?> json = jsonDecode(source) as Map<String, Object?>;
    final Map<String, Object?> raw = json['entries'] as Map<String, Object?>? ?? const {};
    return AnnotationDocument(
      deviceId: json['deviceId'] as String? ?? '',
      revision: (json['revision'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.parse(json['updatedAt'] as String? ?? '1970-01-01T00:00:00Z'),
      entries: <String, AnnotationEntry>{
        for (final MapEntry<String, Object?> entry in raw.entries)
          entry.key: AnnotationEntry.fromJson(entry.value! as Map<String, Object?>),
      },
    );
  }
}
