import Foundation

/// Loads a catalog of common injuries derived from the named
/// injury profiles in `InjuryFilter`. Each profile is converted
/// to an `Injury` with its default severity and body part.
enum InjuryDataLoader {

    /// Returns all known injuries, one per `InjuryProfile`.
    static func load() -> [Injury] {
        InjuryFilter.profiles.map { profile in
            Injury(
                name: profile.name,
                bodyPart: profile.bodyPart,
                severity: profile.defaultSeverity
            )
        }
    }
}
