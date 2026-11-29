import 'dart:convert';

import 'settings_document.dart';
import 'webdav_client.dart';

/// What one settings round did.
final class SettingsSyncResult {
  const SettingsSyncResult({required this.revision, required this.pulled, required this.pushed});

  final int revision;

  /// True when the server's settings replaced the local ones.
  final bool pulled;

  /// True when the local settings were written to the server.
  final bool pushed;
}

/// This device's settings, plus when they were last edited.
final class SettingsSnapshot {
  const SettingsSnapshot({required this.settings, required this.updatedAt});

  final Map<String, Object?> settings;
  final DateTime updatedAt;
}

/// The device's side of a settings sync.
abstract interface class SettingsSyncStore {
  Future<SettingsSnapshot?> read();

  Future<void> apply(Map<String, Object?> settings);
}

/// Which side wins a settings round.
enum SettingsDecision { push, pull, nothing }

/// Keeps reader settings in step across devices.
///
/// All devices share one file, unlike progress/bookmarks/notes which keep one
/// file per device: settings are a single value, so a per-device layout would
/// mean device A could never see device B's preferences. Last write wins, with
/// "no change" meaning the two payloads are already identical.
final class SettingsSync {
  SettingsSync({
    required this.client,
    required this.store,
    required this.deviceId,
    this.path = 'modoo_reader/settings.json',
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final WebDavClient client;
  final SettingsSyncStore store;
  final String deviceId;
  final String path;
  final DateTime Function() _clock;

  Future<SettingsSyncResult> sync() async {
    final DateTime now = _clock();
    final String? raw = await client.getText(path);
    final SettingsDocument? remote = raw == null ? null : SettingsDocument.decode(raw);
    final SettingsSnapshot? local = await store.read();

    return switch (decide(local: local, remote: remote)) {
      SettingsDecision.nothing => SettingsSyncResult(
        revision: remote?.revision ?? 0,
        pulled: false,
        pushed: false,
      ),
      SettingsDecision.pull => _pull(remote!),
      SettingsDecision.push => _push(local!, remote, now),
    };
  }

  Future<SettingsSyncResult> _pull(SettingsDocument remote) async {
    await store.apply(remote.settings);
    return SettingsSyncResult(revision: remote.revision, pulled: true, pushed: false);
  }

  Future<SettingsSyncResult> _push(
    SettingsSnapshot local,
    SettingsDocument? remote,
    DateTime now,
  ) async {
    final int revision = (remote?.revision ?? 0) + 1;
    await client.ensureCollection(_folder);
    await client.putText(
      path,
      SettingsDocument(
        deviceId: deviceId,
        revision: revision,
        updatedAt: now,
        settings: local.settings,
      ).encode(),
    );
    return SettingsSyncResult(revision: revision, pulled: false, pushed: true);
  }

  /// Pure decision so the interesting part is testable without a server.
  static SettingsDecision decide({
    required SettingsSnapshot? local,
    required SettingsDocument? remote,
  }) {
    if (remote == null) return local == null ? SettingsDecision.nothing : SettingsDecision.push;
    if (local == null) return SettingsDecision.pull;
    if (_same(local.settings, remote.settings)) return SettingsDecision.nothing;
    final int localMs = local.updatedAt.toUtc().millisecondsSinceEpoch;
    final int remoteMs = remote.updatedAt.toUtc().millisecondsSinceEpoch;
    return remoteMs > localMs ? SettingsDecision.pull : SettingsDecision.push;
  }

  static bool _same(Map<String, Object?> a, Map<String, Object?> b) =>
      jsonEncode(_sorted(a)) == jsonEncode(_sorted(b));

  /// Key order must not decide whether two settings are equal.
  static Map<String, Object?> _sorted(Map<String, Object?> map) {
    final List<String> keys = map.keys.toList()..sort();
    return <String, Object?>{for (final String key in keys) key: map[key]};
  }

  String get _folder {
    final int slash = path.lastIndexOf('/');
    return slash <= 0 ? '' : path.substring(0, slash);
  }
}
