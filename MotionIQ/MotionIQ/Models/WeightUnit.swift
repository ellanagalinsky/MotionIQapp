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

    /// "135 lb" or "61 kg", whole numbers.
    func format(lbs: Double) -> String {
        "\(Int(display(lbs: lbs).rounded())) \(symbol)"
    }
}
