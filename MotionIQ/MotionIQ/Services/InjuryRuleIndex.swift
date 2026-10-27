import Foundation

/// Resolves the app's injuries (body region, side, severity and, when the
/// person picked a diagnosis, a catalog id such as KNEE_ACL) to the clinical
/// `Injuries` rows that key the contraindication, modification and
/// progression tables. Those tables are keyed by ids like "INJ042", which the
/// app never knew; this index is the bridge.
///
/// Resolution per injury:
/// 1. rows in the same region (`region_key`) whose side is bilateral or the
///    injured side;
/// 2. of those, the rows for the picked diagnosis (`catalog_id`) when any
///    exist, otherwise every diagnosis in the region;
/// 3. of those, the rows at the person's severity when the diagnosis comes
///    in grades, otherwise the grades at or below it, otherwise all.
struct InjuryRuleIndex {

    struct Match {
        /// Clinical rows describing this injury, by INJ id.
        let injuryIDs: Set<String>
        /// True when chosen by diagnosis, not just by region. Region-level
        /// matches are a union over every diagnosis in the region, so they are
        /// applied a little more cautiously.
        let isDiagnosisSpecific: Bool
        let severity: Severity
    }

    /// What a set of contraindication rows asks the generator to do.
    enum Verdict {
        case allowed
        /// Keep the exercise but rank it lower.
        case caution(reason: String)
        /// Keep the exercise only with a documented modification; drop it otherwise.
        case modify(reason: String)
        /// Drop the exercise.
        case block(reason: String)

        var isBlocked: Bool { if case .block = self { return true } else { return false } }
        var needsModification: Bool { if case .modify = self { return true } else { return false } }
        var reason: String? {
            switch self {
            case .allowed: return nil
            case .caution(let r), .modify(let r), .block(let r): return r
            }
        }
    }

    private let matches: [UUID: Match]
    /// Every INJ id that describes any of the person's injuries.
    let allInjuryIDs: Set<String>
    /// Every INJ id in the same region and side as any of the person's
    /// injuries, at or below its severity. Wider than `allInjuryIDs`: used
    /// for advice (modification and regression notes), never for blocking,
    /// since a note written for a neighbouring diagnosis is still useful and
    /// the rows for any one diagnosis are few.
    let regionInjuryIDs: Set<String>
    /// INJ id → region key, so a rule row can be explained.
    private let regionByInjuryID: [String: String]

    static let empty = InjuryRuleIndex(matches: [:], allInjuryIDs: [], regionInjuryIDs: [], regionByInjuryID: [:])

    private init(matches: [UUID: Match], allInjuryIDs: Set<String>, regionInjuryIDs: Set<String>, regionByInjuryID: [String: String]) {
        self.matches = matches
        self.allInjuryIDs = allInjuryIDs
        self.regionInjuryIDs = regionInjuryIDs
        self.regionByInjuryID = regionByInjuryID
    }

    init(injuries: [Injury], catalog: [SupabaseInjury]) {
        var matches: [UUID: Match] = [:]
        var all: Set<String> = []
        var regionWide: Set<String> = []
        var regionByID: [String: String] = [:]
        for row in catalog {
            if let key = row.resolvedRegionKey { regionByID[row.injuryId] = key }
        }

        for injury in injuries where injury.isActive {
            guard let region = ExerciseFilterService.injuredRegionKeys(from: [injury]).first else { continue }
            let level = Self.level(for: injury.severity)
            let sides = Self.acceptableSides(for: injury.side)

            let inRegion = catalog.filter { row in
                row.resolvedRegionKey == region
                    && sides.contains((row.side ?? "bilateral").lowercased())
            }
            guard !inRegion.isEmpty else { continue }
            regionWide.formUnion(inRegion.filter { ($0.severityLevel ?? 0) <= level }.map(\.injuryId))

            let byDiagnosis = injury.catalogId.map { id in
                inRegion.filter { $0.catalogId?.uppercased() == id.uppercased() }
            } ?? []
            let specific = !byDiagnosis.isEmpty
            let candidates = specific ? byDiagnosis : inRegion

            // Grade: exact level first, then anything at or below, then all
            let exact = candidates.filter { $0.severityLevel == nil || $0.severityLevel == level }
            let atOrBelow = candidates.filter { ($0.severityLevel ?? 0) <= level }
            let chosen = !exact.isEmpty ? exact : (!atOrBelow.isEmpty ? atOrBelow : candidates)

            let ids = Set(chosen.map(\.injuryId))
            matches[injury.id] = Match(injuryIDs: ids, isDiagnosisSpecific: specific, severity: injury.severity)
            all.formUnion(ids)
        }
        self.init(matches: matches, allInjuryIDs: all, regionInjuryIDs: regionWide.union(all), regionByInjuryID: regionByID)
    }

    var isEmpty: Bool { matches.isEmpty }

    func match(for injury: Injury) -> Match? { matches[injury.id] }

    /// True when `injuryID` (an INJ id) describes any of the person's injuries.
    func covers(_ injuryID: String) -> Bool { allInjuryIDs.contains(injuryID) }

    /// True when `injuryID` is in the same region and side as one of the
    /// person's injuries, at or below its severity (advice only).
    func coversRegion(_ injuryID: String) -> Bool { regionInjuryIDs.contains(injuryID) }

    func regionKey(forInjuryID id: String) -> String? { regionByInjuryID[id] }

    /// The strongest action the contraindication rows for one exercise demand.
    ///
    /// - severe (3): block
    /// - moderate (2): block for a moderate or severe injury, or when the rows
    ///   are for the picked diagnosis; modify-or-block when a modification is
    ///   on file is decided by the caller through `.modify`
    /// - mild (1): caution (rank lower)
    func verdict(for rows: [ContraindicationRow]) -> Verdict {
        guard !isEmpty, !rows.isEmpty else { return .allowed }
        var strongest: Verdict = .allowed
        var rank = 0

        for match in matches.values {
            let relevant = rows.filter { match.injuryIDs.contains($0.injuryId) }
            guard !relevant.isEmpty else { continue }
            let top = relevant.max { ExerciseFilterService.parseSeverity($0.minSeverity) < ExerciseFilterService.parseSeverity($1.minSeverity) }!
            let severity = ExerciseFilterService.parseSeverity(top.minSeverity)
            let reason = top.reason?.trimmingCharacters(in: .whitespacesAndNewlines)
            let why = (reason?.isEmpty == false ? reason! : "Listed as contraindicated for this injury")

            let candidate: (Verdict, Int)
            switch severity {
            case 3:
                candidate = (.block(reason: why), 3)
            case 2:
                let injuryLevel = Self.level(for: match.severity)
                candidate = (injuryLevel >= 2 || match.isDiagnosisSpecific) ? (.modify(reason: why), 2) : (.caution(reason: why), 1)
            case 1:
                candidate = (.caution(reason: why), 1)
            default:
                continue
            }
            if candidate.1 > rank { strongest = candidate.0; rank = candidate.1 }
        }
        return strongest
    }

    // MARK: - Helpers

    static func level(for severity: Severity) -> Int {
        switch severity {
        case .mild:     return 1
        case .moderate: return 2
        case .severe:   return 3
        }
    }

    private static func acceptableSides(for side: Side) -> Set<String> {
        switch side {
        case .left:   return ["bilateral", "left"]
        case .right:  return ["bilateral", "right"]
        case .both:   return ["bilateral", "left", "right"]
        case .center: return ["bilateral"]
        }
    }
}
