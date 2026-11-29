import 'dart:convert';

import 'conflict_resolver.dart';

/// Reading position of one book.
///
/// The key is the title, not the local row id: ids are per-device, and two
/// devices importing the same file must agree on what "this book" means.
final class ProgressEntry {
  const ProgressEntry({
    required this.title,
    required this.chapterIndex,
    required this.charOffset,
    required this.revision,
    required this.updatedAt,
  });

  final String title;
  final int chapterIndex;
  final int charOffset;

  /// Bumped on every local write; the primary key of the conflict rule.
  final int revision;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'title': title,
    'chapterIndex': chapterIndex,
    'charOffset': charOffset,
    'revision': revision,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  static ProgressEntry fromJson(Map<String, Object?> json) => ProgressEntry(
    title: json['title']! as String,
    chapterIndex: (json['chapterIndex']! as num).toInt(),
    charOffset: (json['charOffset']! as num).toInt(),
    revision: (json['revision']! as num).toInt(),
    updatedAt: DateTime.parse(json['updatedAt']! as String),
  );

  ProgressEntry copyWith({
    int? chapterIndex,
    int? charOffset,
    int? revision,
    DateTime? updatedAt,
  }) => ProgressEntry(
    title: title,
    chapterIndex: chapterIndex ?? this.chapterIndex,
    charOffset: charOffset ?? this.charOffset,
    revision: revision ?? this.revision,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// One device's progress file: `progress/<deviceId>.json`.
///
/// A single document per device keeps the remote side trivially inspectable —
/// anything that can read a JSON file can see what the app would upload.
final class ProgressDocument {
  const ProgressDocument({
    required this.deviceId,
    required this.revision,
    required this.updatedAt,
    required this.entries,
  });

  final String deviceId;
  final int revision;
  final DateTime updatedAt;
  final Map<String, ProgressEntry> entries;

  static const int formatVersion = 1;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': formatVersion,
    'deviceId': deviceId,
    'revision': revision,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'entries': <String, Object?>{
      for (final MapEntry<String, ProgressEntry> entry in entries.entries)
        entry.key: entry.value.toJson(),
    },
  };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  static ProgressDocument decode(String source) {
    final Map<String, Object?> json = jsonDecode(source) as Map<String, Object?>;
    final Map<String, Object?> raw = json['entries'] as Map<String, Object?>? ?? const {};
    return ProgressDocument(
      deviceId: json['deviceId'] as String? ?? '',
      revision: (json['revision'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.parse(json['updatedAt'] as String? ?? '1970-01-01T00:00:00Z'),
      entries: <String, ProgressEntry>{
        for (final MapEntry<String, Object?> entry in raw.entries)
          entry.key: ProgressEntry.fromJson(entry.value! as Map<String, Object?>),
      },
    );
  }

  ProgressDocument copyWith({
    int? revision,
    DateTime? updatedAt,
    Map<String, ProgressEntry>? entries,
  }) => ProgressDocument(
    deviceId: deviceId,
    revision: revision ?? this.revision,
    updatedAt: updatedAt ?? this.updatedAt,
    entries: entries ?? this.entries,
  );
}

/// What to do with the two copies of a document.
///
/// Returns the document that should become the new state on both sides.
ProgressDocument mergeProgress({
  required ProgressDocument local,
  ProgressDocument? remote,
  required DateTime now,
}) {
  if (remote == null) {
    return local.copyWith(revision: local.revision + 1, updatedAt: now);
  }
  final SyncChoice choice = resolveProgressConflict(
    localRevision: local.revision,
    remoteRevision: remote.revision,
    localUpdatedAt: local.updatedAt,
    remoteUpdatedAt: remote.updatedAt,
  );
  switch (choice) {
    case SyncChoice.keepRemote:
      return remote;
    case SyncChoice.keepLocal:
      return local.copyWith(revision: remote.revision + 1, updatedAt: now);
    case SyncChoice.keepBoth:
      // Same revision and same timestamp: nothing to pick, so keep the union so
      // neither device loses a book it has read.
      return local.copyWith(
        revision: remote.revision + 1,
        updatedAt: now,
        entries: <String, ProgressEntry>{...remote.entries, ...local.entries},
      );
  }
}
