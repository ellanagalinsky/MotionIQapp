import Foundation

/// The database stores rehab phases as snake_case strings
/// (`user_injuries.rehab_phase`, `progression_rules.rehab_phase`); the app's
/// enum uses camelCase raw values. These keep the two in step.
/// `nonisolated` because the decoder calling this runs off the main actor.
nonisolated extension RehabPhase {
    init?(serverValue: String) {
        switch serverValue {
        case "acute":              self = .acute
        case "subacute":           self = .subacute
        case "return_to_function": self = .returnToFunction
        case "return_to_sport":    self = .returnToSport
        default:                   return nil
        }
    }

    var serverValue: String {
        switch self {
        case .acute:            "acute"
        case .subacute:         "subacute"
        case .returnToFunction: "return_to_function"
        case .returnToSport:    "return_to_sport"
        }
    }
}
