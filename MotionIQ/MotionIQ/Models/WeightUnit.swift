import Foundation

/// How the person likes to see and type loads. Everything is stored in
/// pounds; only the screens convert.
enum WeightUnit: String, CaseIterable, Codable {
    case pounds = "lb"
    case kilograms = "kg"

    static let poundsPerKilogram = 2.20462

    var label: String {
        switch self {
        case .pounds:    "Pounds (lb)"
        case .kilograms: "Kilograms (kg)"
        }
    }

    var symbol: String { rawValue }

    var other: WeightUnit { self == .pounds ? .kilograms : .pounds }

    /// A stored pound value in this unit.
    func display(lbs: Double) -> Double {
        self == .pounds ? lbs : lbs / Self.poundsPerKilogram
    }

    /// A value typed in this unit, back to stored pounds.
    func toLbs(_ value: Double) -> Double {
        self == .pounds ? value : value * Self.poundsPerKilogram
    }

    /// "135 lb", "137.5 lb", "62.5 kg": to the nearest half, since plates
    /// and dumbbells come in halves (2.5 lb, 2.5 kg), with no trailing ".0".
    func format(lbs: Double) -> String {
        "\(Self.trimmed(display(lbs: lbs))) \(symbol)"
    }

    /// A value in this unit to the nearest half, as text.
    static func trimmed(_ value: Double) -> String {
        let halves = (value * 2).rounded() / 2
        return halves == halves.rounded() ? String(Int(halves)) : String(format: "%.1f", halves)
    }
}
