import Foundation

/// Which catalog exercises the person's equipment allows.
///
/// Catalog equipment strings are free text ("cable_machine", "Resistance
/// Band", "trap_bar", "Towel"). Only tokens that name a real piece of gym kit
/// gate an exercise; anything else (bodyweight, a wall, a chair, a towel) is
/// always available.
enum EquipmentAvailability {

    /// Gym kit tokens and the `Equipment` choice that covers each. The first
    /// matching token decides, so "cable machine" needs a cable stack, not
    /// also a machine.
    private static let requirements: [(token: String, covers: Equipment)] = [
        ("cable", .cable),
        ("barbell", .barbell), ("trap bar", .barbell), ("landmine", .barbell),
        ("ez bar", .barbell), ("ez-bar", .barbell), ("weight plate", .barbell),
        ("dumbbell", .dumbbell),
        ("kettlebell", .kettlebell),
        ("machine", .machine), ("sled", .machine), ("smith", .machine), ("battle rope", .machine),
        ("band", .resistanceBands),
        ("pull-up bar", .pullUpBar), ("pull up bar", .pullUpBar), ("pullup bar", .pullUpBar),
        ("chin-up bar", .pullUpBar), ("rings", .pullUpBar),
        ("bench", .bench), ("box", .bench),
        ("rack", .rack),
        ("foam roller", .foam_roller),
        ("medicine ball", .medicineBall),
        ("stability ball", .stabilityBall), ("swiss ball", .stabilityBall), ("bosu", .stabilityBall),
        ("trx", .trx), ("suspension", .trx),
    ]

    /// Keeps the exercises the person can do with `equipment`. An empty list
    /// means "everything". If gating would leave fewer than `floor` rows, the
    /// whole pool is kept rather than shipping a near-empty programme.
    static func allowed(_ pool: [Exercise], equipment: [Equipment], floor: Int = 25) -> [Exercise] {
        guard !equipment.isEmpty else { return pool }
        let owned = Set(equipment)
        let allowed = pool.filter { exercise in
            exercise.equipment.allSatisfy { item in
                guard let needs = requirement(for: item) else { return true }
                return owned.contains(needs)
            }
        }
        return allowed.count >= floor ? allowed : pool
    }

    /// The piece of kit a catalog equipment string needs, or nil when none.
    static func requirement(for item: String) -> Equipment? {
        let lower = item.lowercased().replacingOccurrences(of: "_", with: " ")
        if lower.contains("bodyweight") { return nil }
        return requirements.first { lower.contains($0.token) }?.covers
    }
}
