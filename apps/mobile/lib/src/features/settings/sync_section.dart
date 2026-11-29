import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_l10n/modoo_l10n.dart';
import 'package:modoo_sync/modoo_sync.dart';
import 'package:modoo_ui/modoo_ui.dart';

import '../../providers/app_providers.dart';
import 'annotation_sync_store.dart';
import 'bookmark_sync_store.dart';
import 'progress_sync_store.dart';
import 'settings_sync_store.dart';

/// WebDAV form plus the one button that actually syncs.
///
/// Syncing is manual on purpose: a background loop would need a scheduler, and
/// a wrong password should not pop up while someone is reading.
class SyncSection extends ConsumerStatefulWidget {
  const SyncSection({super.key});

  @override
  ConsumerState<SyncSection> createState() => _SyncSectionState();
}

class _SyncSectionState extends ConsumerState<SyncSection> {
  final TextEditingController _url = TextEditingController();
  final TextEditingController _user = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _loaded = false;
  bool _busy = false;
  String? _status;

  @override
  void dispose() {
    _url.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ModooLocalizations strings = context.l10n;
    final AsyncValue<SyncConfig> config = ref.watch(syncConfigProvider);
    if (!_loaded && config.hasValue) {
      _loaded = true;
      final SyncConfig value = config.requireValue;
      _url.text = value.baseUrl;
      _user.text = value.username;
      _password.text = value.password;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.md),
          child: Text(strings.syncHint, style: Theme.of(context).textTheme.bodySmall),
        ),
        _field(_url, strings.syncServer, TextInputType.url),
        _field(_user, strings.syncUsername, TextInputType.text),
        _field(_password, strings.syncPassword, TextInputType.text, obscure: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, 0),
          child: FilledButton.icon(
            onPressed: _busy ? null : _run,
            icon: const Icon(Icons.sync),
            label: Text(strings.syncNow),
          ),
        ),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl, 0),
            child: Text(_status!, style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    TextInputType keyboard, {
    bool obscure = false,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.sm),
    child: TextField(
      controller: controller,
      keyboardType: keyboard,
      obscureText: obscure,
      decoration: InputDecoration(labelText: label),
    ),
  );

  Future<void> _run() async {
    final ModooLocalizations strings = context.l10n;
    // Grabbed before the first await: the result is reported after the network
    // round trip, when the widget may no longer be mounted.
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final SyncConfig config = SyncConfig(
      baseUrl: _url.text.trim(),
      username: _user.text.trim(),
      password: _password.text,
    );
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await ref.read(syncConfigRepositoryProvider).save(config);
      if (!config.isConfigured) {
        setState(() => _status = strings.syncNotConfigured);
        return;
      }
      final WebDavClient client = WebDavClient(
        baseUrl: config.baseUrl,
        username: config.username,
        password: config.password,
      );
      try {
        final ProgressSync sync = ProgressSync(
          client: client,
          store: RepositoryProgressStore(
            progress: ref.read(progressRepositoryProvider),
            books: ref.read(bookRepositoryProvider),
            deviceId: ref.read(deviceIdProvider),
          ),
          deviceId: ref.read(deviceIdProvider),
        );
        final ProgressSyncResult result = await sync.sync();
        final BookmarkSyncResult marks = await BookmarkSync(
          client: client,
          store: RepositoryBookmarkStore(
            bookmarks: ref.read(bookmarkRepositoryProvider),
            books: ref.read(bookRepositoryProvider),
          ),
          deviceId: ref.read(deviceIdProvider),
        ).sync();
        final AnnotationSyncResult notes = await AnnotationSync(
          client: client,
          store: RepositoryAnnotationStore(
            annotations: ref.read(annotationRepositoryProvider),
            books: ref.read(bookRepositoryProvider),
          ),
          deviceId: ref.read(deviceIdProvider),
        ).sync();
        // Settings last: a pulled layout should not be measured against, or
        // overwritten by, the settings this round started with.
        final SettingsSyncResult settings = await SettingsSync(
          client: client,
          store: RepositorySettingsStore(ref.read(settingsRepositoryProvider)),
          deviceId: ref.read(deviceIdProvider),
        ).sync();
        // gen-l10n emits placeholders in alphabetical order, so this reads
        // (downloaded, revision, uploaded) even though the ARB lists them in
        // a different order. Keep the call in sync with the generated getter.
        final String summary = <String>[
          strings.syncDone(result.downloaded, result.revision, result.uploaded),
          if (marks.uploaded > 0) strings.syncBookmarksUp(marks.uploaded),
          if (marks.downloaded > 0) strings.syncBookmarksDown(marks.downloaded),
          if (notes.uploaded > 0) strings.syncNotesUp(notes.uploaded),
          if (notes.downloaded > 0) strings.syncNotesDown(notes.downloaded),
          if (settings.pulled) strings.syncSettingsIn,
          if (settings.pushed) strings.syncSettingsOut,
        ].join(' ');
        if (settings.pulled) {
          // The pulled layout is in SQLite now, but the reader holds an
          // in-memory copy read at launch; reloading makes the new typography
          // visible without asking the user to restart.
          await ref.read(readerSettingsControllerProvider.notifier).reload();
        }
        if (mounted) setState(() => _status = summary);
        messenger.showSnackBar(SnackBar(content: Text(summary)));
      } finally {
        client.close();
      }
    } on SyncException catch (error) {
      final String message = strings.syncFailed(error.message);
      if (mounted) setState(() => _status = message);
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
