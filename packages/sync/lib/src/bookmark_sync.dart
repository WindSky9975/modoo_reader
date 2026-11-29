import 'bookmark_document.dart';
import 'webdav_client.dart';

/// What one bookmark round changed.
final class BookmarkSyncResult {
  const BookmarkSyncResult({
    required this.revision,
    required this.uploaded,
    required this.downloaded,
  });

  final int revision;
  final int uploaded;
  final int downloaded;
}

/// The device's side of a bookmark sync.
abstract interface class BookmarkSyncStore {
  Future<List<BookmarkEntry>> readEntries();

  Future<void> applyEntries(List<BookmarkEntry> entries);
}

/// Merges this device's bookmarks with the one file on a WebDAV server.
///
/// Same shape as the progress sync: the union of keys wins, a key both sides
/// know keeps the newer `updatedAt`, and a round that changes nothing does not
/// write. Bookmarks are additive by nature — a missing remote bookmark means
/// "never saved there", never "deleted here", so the merge only adds.
final class BookmarkSync {
  BookmarkSync({
    required this.client,
    required this.store,
    required this.deviceId,
    this.folder = 'modoo_reader/bookmarks',
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final WebDavClient client;
  final BookmarkSyncStore store;
  final String deviceId;
  final String folder;
  final DateTime Function() _clock;

  Future<BookmarkSyncResult> sync() async {
    final DateTime now = _clock();
    final String path = '$folder/$deviceId.json';

    final String? raw = await client.getText(path);
    final BookmarkDocument? remote = raw == null ? null : BookmarkDocument.decode(raw);

    final Map<String, BookmarkEntry> local = <String, BookmarkEntry>{
      for (final BookmarkEntry entry in await store.readEntries()) entry.key: entry,
    };
    final Map<String, BookmarkEntry> remoteEntries = remote?.entries ?? <String, BookmarkEntry>{};
    final Map<String, BookmarkEntry> merged = mergeEntries(local: local, remote: remoteEntries);

    final int uploaded = local.keys.where((String key) => !remoteEntries.containsKey(key)).length;
    final int downloaded = remoteEntries.keys.where((String key) => !local.containsKey(key)).length;
    final int remoteRevision = remote?.revision ?? 0;
    final bool write = remote == null || _changed(local, merged) || _changed(remoteEntries, merged);

    if (write) {
      await client.ensureCollection(folder);
      await client.putText(
        path,
        BookmarkDocument(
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

    return BookmarkSyncResult(
      revision: write ? remoteRevision + 1 : remoteRevision,
      uploaded: uploaded,
      downloaded: downloaded,
    );
  }

  /// Union of both sides; a key on both keeps the newer timestamp.
  static Map<String, BookmarkEntry> mergeEntries({
    required Map<String, BookmarkEntry> local,
    required Map<String, BookmarkEntry> remote,
  }) {
    final Map<String, BookmarkEntry> merged = <String, BookmarkEntry>{...remote, ...local};
    for (final String key in local.keys) {
      final BookmarkEntry? other = remote[key];
      if (other == null) continue;
      merged[key] = _newer(local[key]!, other);
    }
    return merged;
  }

  static BookmarkEntry _newer(BookmarkEntry a, BookmarkEntry b) {
    final int aMs = a.updatedAt.toUtc().millisecondsSinceEpoch;
    final int bMs = b.updatedAt.toUtc().millisecondsSinceEpoch;
    return aMs >= bMs ? a : b;
  }

  static bool _changed(Map<String, BookmarkEntry> before, Map<String, BookmarkEntry> after) {
    if (before.length != after.length) return true;
    for (final MapEntry<String, BookmarkEntry> entry in after.entries) {
      final BookmarkEntry? old = before[entry.key];
      if (old == null) return true;
      if (old.note != entry.value.note || old.excerpt != entry.value.excerpt) return true;
    }
    return false;
  }
}
