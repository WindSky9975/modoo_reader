import 'annotation_document.dart';
import 'webdav_client.dart';

/// What one note round changed.
final class AnnotationSyncResult {
  const AnnotationSyncResult({
    required this.revision,
    required this.uploaded,
    required this.downloaded,
  });

  final int revision;
  final int uploaded;
  final int downloaded;
}

/// The device's side of a note sync.
abstract interface class AnnotationSyncStore {
  Future<List<AnnotationEntry>> readEntries();

  Future<void> applyEntries(List<AnnotationEntry> entries);
}

/// Merges paragraph notes across devices.
///
/// Same rules as bookmarks: union of keys, newer `updatedAt` wins for a key
/// both sides know, and a round that changes nothing does not write. Notes are
/// additive here too — a note missing remotely means it was never written
/// there, and deleting a note stays a local act.
final class AnnotationSync {
  AnnotationSync({
    required this.client,
    required this.store,
    required this.deviceId,
    this.folder = 'modoo_reader/notes',
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final WebDavClient client;
  final AnnotationSyncStore store;
  final String deviceId;
  final String folder;
  final DateTime Function() _clock;

  Future<AnnotationSyncResult> sync() async {
    final DateTime now = _clock();
    final String path = '$folder/$deviceId.json';

    final String? raw = await client.getText(path);
    final AnnotationDocument? remote = raw == null ? null : AnnotationDocument.decode(raw);

    final Map<String, AnnotationEntry> local = <String, AnnotationEntry>{
      for (final AnnotationEntry entry in await store.readEntries()) entry.key: entry,
    };
    final Map<String, AnnotationEntry> remoteEntries =
        remote?.entries ?? <String, AnnotationEntry>{};
    final Map<String, AnnotationEntry> merged = mergeEntries(local: local, remote: remoteEntries);

    final int uploaded = local.keys.where((String key) => !remoteEntries.containsKey(key)).length;
    final int downloaded = remoteEntries.keys.where((String key) => !local.containsKey(key)).length;
    final int remoteRevision = remote?.revision ?? 0;
    final bool write = remote == null || _changed(local, merged) || _changed(remoteEntries, merged);

    if (write) {
      await client.ensureCollection(folder);
      await client.putText(
        path,
        AnnotationDocument(
          deviceId: deviceId,
          revision: remoteRevision + 1,
          updatedAt: now,
          entries: merged,
        ).encode(),
      );
    }
    if (_changed(local, merged)) {
      await store.applyEntries(merged.values.toList(growable: false));
    }

    return AnnotationSyncResult(
      revision: write ? remoteRevision + 1 : remoteRevision,
      uploaded: uploaded,
      downloaded: downloaded,
    );
  }

  /// Union of both sides; a key on both keeps the newer timestamp.
  static Map<String, AnnotationEntry> mergeEntries({
    required Map<String, AnnotationEntry> local,
    required Map<String, AnnotationEntry> remote,
  }) {
    final Map<String, AnnotationEntry> merged = <String, AnnotationEntry>{...remote, ...local};
    for (final String key in local.keys) {
      final AnnotationEntry? other = remote[key];
      if (other == null) continue;
      merged[key] = _newer(local[key]!, other);
    }
    return merged;
  }

  static AnnotationEntry _newer(AnnotationEntry a, AnnotationEntry b) {
    final int aMs = a.updatedAt.toUtc().millisecondsSinceEpoch;
    final int bMs = b.updatedAt.toUtc().millisecondsSinceEpoch;
    return aMs >= bMs ? a : b;
  }

  static bool _changed(Map<String, AnnotationEntry> before, Map<String, AnnotationEntry> after) {
    if (before.length != after.length) return true;
    for (final MapEntry<String, AnnotationEntry> entry in after.entries) {
      final AnnotationEntry? old = before[entry.key];
      if (old == null) return true;
      if (old.body != entry.value.body || old.highlighted != entry.value.highlighted) return true;
    }
    return false;
  }
}
