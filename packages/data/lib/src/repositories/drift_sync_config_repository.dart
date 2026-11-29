import 'dart:convert';

import 'package:modoo_domain/modoo_domain.dart';

import '../database/app_database.dart';
import '../database/tables.dart';

/// Drift-backed [SyncConfigRepository].
///
/// One JSON row under the `sync` key, next to the reader preferences. The
/// password is stored as-is: the app database is private to the app on every
/// platform we ship, and a keystore-backed store needs another plugin — that
/// upgrade belongs with the release work, not with the sync plumbing.
final class DriftSyncConfigRepository implements SyncConfigRepository {
  DriftSyncConfigRepository(this._db);

  final AppDatabase _db;

  static const String _key = 'sync';

  @override
  Future<SyncConfig> read() async {
    final SettingRow? row = await (_db.select(
      _db.appSettings,
    )..where((AppSettings table) => table.key.equals(_key))).getSingleOrNull();
    if (row == null) return SyncConfig.empty;
    final Object? decoded = jsonDecode(row.value);
    if (decoded is! Map<String, Object?>) return SyncConfig.empty;
    return SyncConfig.fromJson(decoded);
  }

  @override
  Future<void> save(SyncConfig config) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: _key, value: jsonEncode(config.toJson())),
        );
  }
}
