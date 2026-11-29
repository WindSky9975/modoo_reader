import 'progress_document.dart';
import 'webdav_client.dart';

/// What one sync round changed.
final class ProgressSyncResult {
  const ProgressSyncResult({
    required this.revision,
    required this.uploaded,
    required this.downloaded,
    required this.remote,
  });

  /// Revision of the document that now sits on the server.
  final int revision;

  /// Books this device added for the server.
  final int uploaded;

  /// Books the server had and this device did not.
  final int downloaded;

  /// True when the server already held a document before this round.
  final bool remote;
}

/// The device's side of a sync: read the local entries, apply the merged ones.
///
/// Kept as an interface so [ProgressSync] can be tested without a database and
/// so the app can map titles to book ids however it likes.
abstract interface class ProgressSyncStore {
  /// Local progress, one entry per book title.
  Future<List<ProgressEntry>> readEntries();

  /// Writes the merged entries back.
  Future<void> applyEntries(List<ProgressEntry> entries);
}

/// Merges this device's progress with the one on a WebDAV server.
///
/// **Merging happens per book, not per document.** Two devices that read
/// different books each own a document; picking one document (the rule in
/// [mergeProgress]) would silently drop the other device's books. So the union
/// of titles is always kept and, for a title both sides know, the newer
/// `updatedAt` wins. Timestamps are the only signal that travels between
/// devices — a per-device revision counter is meaningless on the other machine.
final class ProgressSync {
  ProgressSync({
    required this.client,
    required this.store,
    required this.deviceId,
    this.folder = 'modoo_reader/progress',
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final WebDavClient client;
  final ProgressSyncStore store;
  final String deviceId;
  final String folder;
  final DateTime Function() _clock;

  /// Pulls, merges and pushes in one round trip.
  Future<ProgressSyncResult> sync() async {
    final DateTime now = _clock();
    final String path = '$folder/$deviceId.json';

    final String? raw = await client.getText(path);
    final ProgressDocument? remote = raw == null ? null : ProgressDocument.decode(raw);

    final Map<String, ProgressEntry> local = <String, ProgressEntry>{
      for (final ProgressEntry entry in await store.readEntries()) entry.title: entry,
    };
    final Map<String, ProgressEntry> remoteEntries = remote?.entries ?? <String, ProgressEntry>{};

    final Map<String, ProgressEntry> merged = mergeEntries(local: local, remote: remoteEntries);
    final int uploaded = local.keys
        .where((String title) => !remoteEntries.containsKey(title))
        .length;
    final int downloaded = remoteEntries.keys
        .where((String title) => !local.containsKey(title))
        .length;

    final int remoteRevision = remote?.revision ?? 0;
    final int revision = remoteRevision + 1;
    // A round trip that merges to the same content on both sides is a no-op:
    // writing anyway would bump the revision forever and make every device look
    // like it changed something.
    final bool changed =
        remote == null || _changed(local, merged) || _changed(remoteEntries, merged);

    if (changed) {
      final ProgressDocument document = ProgressDocument(
        deviceId: deviceId,
        revision: revision,
        updatedAt: now,
        entries: merged,
      );
      await client.ensureCollection(folder);
      await client.putText(path, document.encode());
    }
    if (_changed(local, merged)) {
      await store.applyEntries(merged.values.toList(growable: false));
    }

    return ProgressSyncResult(
      revision: changed ? revision : remoteRevision,
      uploaded: uploaded,
      downloaded: downloaded,
      remote: remote != null,
    );
  }

  /// Union of both sides; for a title on both, the newer timestamp wins.
  static Map<String, ProgressEntry> mergeEntries({
    required Map<String, ProgressEntry> local,
    required Map<String, ProgressEntry> remote,
  }) {
    final Map<String, ProgressEntry> merged = <String, ProgressEntry>{...remote, ...local};
    for (final String title in local.keys) {
      final ProgressEntry? other = remote[title];
      if (other == null) continue;
      merged[title] = _newer(local[title]!, other);
    }
    return merged;
  }

  static ProgressEntry _newer(ProgressEntry a, ProgressEntry b) {
    final int aMs = a.updatedAt.toUtc().millisecondsSinceEpoch;
    final int bMs = b.updatedAt.toUtc().millisecondsSinceEpoch;
    if (aMs != bMs) return aMs > bMs ? a : b;
    return a.revision >= b.revision ? a : b;
  }

  static bool _changed(Map<String, ProgressEntry> before, Map<String, ProgressEntry> after) {
    if (before.length != after.length) return true;
    for (final MapEntry<String, ProgressEntry> entry in after.entries) {
      final ProgressEntry? old = before[entry.key];
      if (old == null) return true;
      if (old.chapterIndex != entry.value.chapterIndex ||
          old.charOffset != entry.value.charOffset) {
        return true;
      }
    }
    return false;
  }
}
