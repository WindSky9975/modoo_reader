/// Version of the plugin contract.
///
/// Plugins declare [versionRange] in their manifest; the host refuses to load
/// a plugin whose declared range does not satisfy [version], marking it
/// `incompatible` instead of crashing (DEVELOPMENT_PLAN §3.4.4).
///
/// 1.0.0 freezes the contract shipped as 0.1.0 plus the settings helpers
/// (ADR-0011). From here on, changes are additive only: a breaking change
/// costs a major bump, an ADR, and a migration note for plugin authors.
abstract final class ModooPluginApi {
  /// Current contract version, SemVer.
  static const String version = '1.0.0';

  /// The range a plugin built against this API should declare.
  ///
  /// Use this constant instead of a literal: manifests that hard-code a range
  /// silently go incompatible the day the contract moves.
  static const String versionRange = '>=1.0.0 <2.0.0';
}
