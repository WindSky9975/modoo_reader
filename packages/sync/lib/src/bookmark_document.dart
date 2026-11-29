import 'dart:convert';

/// One saved spot, in the shape that travels between devices.
///
/// The key is `title#chapter#offset`: the local row id means nothing on another
/// device, while (book title, chapter, offset) is stable as long as the same
/// file was imported.
final class BookmarkEntry {
  const BookmarkEntry({
    required this.title,
    required this.chapterIndex,
    required this.charOffset,
    required this.excerpt,
    this.note,
    required this.updatedAt,
  });

  final String title;
  final int chapterIndex;
  final int charOffset;
  final String excerpt;
  final String? note;
  final DateTime updatedAt;

  String get key => '$title#$chapterIndex#$charOffset';

  Map<String, Object?> toJson() => <String, Object?>{
    'title': title,
    'chapterIndex': chapterIndex,
    'charOffset': charOffset,
    'excerpt': excerpt,
    'note': note,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  static BookmarkEntry fromJson(Map<String, Object?> json) => BookmarkEntry(
    title: json['title']! as String,
    chapterIndex: (json['chapterIndex']! as num).toInt(),
    charOffset: (json['charOffset']! as num).toInt(),
    excerpt: json['excerpt'] as String? ?? '',
    note: json['note'] as String?,
    updatedAt: DateTime.parse(json['updatedAt']! as String),
  );
}

/// One device's bookmark file: `bookmarks/<deviceId>.json`.
final class BookmarkDocument {
  const BookmarkDocument({
    required this.deviceId,
    required this.revision,
    required this.updatedAt,
    required this.entries,
  });

  final String deviceId;
  final int revision;
  final DateTime updatedAt;
  final Map<String, BookmarkEntry> entries;

  static const int formatVersion = 1;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': formatVersion,
    'deviceId': deviceId,
    'revision': revision,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'entries': <String, Object?>{
      for (final MapEntry<String, BookmarkEntry> entry in entries.entries)
        entry.key: entry.value.toJson(),
    },
  };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  static BookmarkDocument decode(String source) {
    final Map<String, Object?> json = jsonDecode(source) as Map<String, Object?>;
    final Map<String, Object?> raw = json['entries'] as Map<String, Object?>? ?? const {};
    return BookmarkDocument(
      deviceId: json['deviceId'] as String? ?? '',
      revision: (json['revision'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.parse(json['updatedAt'] as String? ?? '1970-01-01T00:00:00Z'),
      entries: <String, BookmarkEntry>{
        for (final MapEntry<String, Object?> entry in raw.entries)
          entry.key: BookmarkEntry.fromJson(entry.value! as Map<String, Object?>),
      },
    );
  }
}
