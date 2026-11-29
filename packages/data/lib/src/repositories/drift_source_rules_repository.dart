import 'package:modoo_domain/modoo_domain.dart';

import '../database/app_database.dart';
import '../database/tables.dart';

/// Drift-backed [SourceRulesRepository].
///
/// The rules are stored as the JSON text the user imported, not as parsed
/// objects: a rule that the current engine cannot evaluate should still be
/// readable (and fixable) after an upgrade, and the schema of a rule belongs to
/// `modoo_source_engine`, which this package does not depend on.
final class DriftSourceRulesRepository implements SourceRulesRepository {
  DriftSourceRulesRepository(this._db);

  final AppDatabase _db;

  static const String _key = 'source_rules';

  @override
  Future<String?> readRaw() async {
    final SettingRow? row = await (_db.select(
      _db.appSettings,
    )..where((AppSettings table) => table.key.equals(_key))).getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> saveRaw(String raw) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(AppSettingsCompanion.insert(key: _key, value: raw));
  }
}
