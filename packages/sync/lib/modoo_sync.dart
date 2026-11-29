/// Sync support: the WebDAV layout and the conflict rule.
///
/// Sync is opt-in and only ever uploads progress and bookmarks, never book
/// files (DEVELOPMENT_PLAN §3.8).
library;

export 'src/annotation_document.dart';
export 'src/annotation_sync.dart';
export 'src/bookmark_document.dart';
export 'src/bookmark_sync.dart';
export 'src/conflict_resolver.dart';
export 'src/progress_document.dart';
export 'src/progress_sync.dart';
export 'src/settings_document.dart';
export 'src/settings_sync.dart';
export 'src/webdav_client.dart';
export 'src/webdav_path.dart';
