import 'package:modoo_sync/modoo_sync.dart';
import 'package:test/test.dart';

SettingsSnapshot _local(Map<String, Object?> settings, String updatedAt) =>
    SettingsSnapshot(settings: settings, updatedAt: DateTime.parse(updatedAt));

SettingsDocument _remote(Map<String, Object?> settings, String updatedAt, {int revision = 1}) =>
    SettingsDocument(
      deviceId: 'other-device',
      revision: revision,
      updatedAt: DateTime.parse(updatedAt),
      settings: settings,
    );

void main() {
  group('SettingsDocument', () {
    test('round-trips settings including fields this build does not know', () {
      final SettingsDocument document = SettingsDocument(
        deviceId: 'device-a',
        revision: 3,
        updatedAt: DateTime.utc(2026, 11, 29, 10, 30),
        settings: <String, Object?>{'fontSize': 21.0, 'futureField': 'keep me'},
      );
      final SettingsDocument decoded = SettingsDocument.decode(document.encode());
      expect(decoded.deviceId, 'device-a');
      expect(decoded.revision, 3);
      expect(decoded.updatedAt, DateTime.utc(2026, 11, 29, 10, 30));
      expect(decoded.settings['futureField'], 'keep me');
    });

    test('falls back to empty settings for a hand-edited file', () {
      final SettingsDocument decoded = SettingsDocument.decode('{"revision": "nope"}');
      expect(decoded.revision, 0);
      expect(decoded.deviceId, '');
      expect(decoded.settings, isEmpty);
      expect(decoded.updatedAt.millisecondsSinceEpoch, 0);
    });
  });

  group('SettingsSync.decide', () {
    test('pushes when the server has nothing yet', () {
      expect(
        SettingsSync.decide(
          local: _local(<String, Object?>{'fontSize': 19.0}, '2026-11-29T10:00:00Z'),
          remote: null,
        ),
        SettingsDecision.push,
      );
    });

    test('pulls when this device has no settings yet', () {
      expect(
        SettingsSync.decide(
          local: null,
          remote: _remote(<String, Object?>{'fontSize': 21.0}, '2026-11-29T10:00:00Z'),
        ),
        SettingsDecision.pull,
      );
    });

    test('does nothing when both sides already agree, whatever the key order', () {
      expect(
        SettingsSync.decide(
          local: _local(<String, Object?>{
            'fontSize': 19.0,
            'themeId': 'paper',
          }, '2026-11-29T09:00:00Z'),
          remote: _remote(<String, Object?>{
            'themeId': 'paper',
            'fontSize': 19.0,
          }, '2026-11-29T10:00:00Z'),
        ),
        SettingsDecision.nothing,
      );
    });

    test('the newer timestamp wins, in both directions', () {
      final Map<String, Object?> older = <String, Object?>{'fontSize': 19.0};
      final Map<String, Object?> newer = <String, Object?>{'fontSize': 23.0};
      expect(
        SettingsSync.decide(
          local: _local(newer, '2026-11-29T12:00:00Z'),
          remote: _remote(older, '2026-11-29T10:00:00Z'),
        ),
        SettingsDecision.push,
      );
      expect(
        SettingsSync.decide(
          local: _local(older, '2026-11-29T10:00:00Z'),
          remote: _remote(newer, '2026-11-29T12:00:00Z'),
        ),
        SettingsDecision.pull,
      );
    });
  });
}
