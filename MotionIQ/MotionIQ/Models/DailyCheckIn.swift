import Foundation

/// One answer to "how are you today?", asked the first time the app opens
/// each day. Each active injury gets its own line so pain is tracked per
/// injury, not for the person as a whole.
struct DailyCheckIn: Codable, Identifiable, Equatable {
    enum Feeling: Int, CaseIterable, Codable, Identifiable {
        case rough = 1, low, okay, good, great

        var id: Int { rawValue }

        var label: String {
            switch self {
            case .rough: "Rough"
            case .low:   "Low"
            case .okay:  "Okay"
            case .good:  "Good"
            case .great: "Great"
            }
        }

        var symbol: String {
            switch self {
            case .rough: "cloud.heavyrain.fill"
            case .low:   "cloud.fill"
            case .okay:  "cloud.sun.fill"
            case .good:  "sun.min.fill"
            case .great: "sun.max.fill"
            }
        }
    }

    enum Trend: String, CaseIterable, Codable, Identifiable {
        case better, same, worse

        var id: String { rawValue }

        var label: String {
            switch self {
            case .better: "Better"
            case .same:   "Same"
            case .worse:  "Worse"
            }
        }
    }

    struct InjuryUpdate: Codable, Equatable, Identifiable {
        let injuryId: UUID
        var trend: Trend
        /// 0–10, nil when the person skipped the scale.
        var pain: Int?
        /// Can the joint move through its full range without pain? The
        /// server's progression rules won't leave a phase until this is
        /// confirmed. nil when the person didn't answer.
        var romFull: Bool? = nil

        var id: UUID { injuryId }
    }

    let id: UUID
    let date: Date
    var feeling: Feeling
    var injuryUpdates: [InjuryUpdate]
    var note: String?

    init(id: UUID = UUID(), date: Date = Date(), feeling: Feeling,
         injuryUpdates: [InjuryUpdate] = [], note: String? = nil) {
        self.id = id
        self.date = date
        self.feeling = feeling
        self.injuryUpdates = injuryUpdates
        self.note = note
    }
}
