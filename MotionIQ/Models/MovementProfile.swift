import Foundation

struct MovementProfile {
    let pattern: MovementPattern
    let isCompound: Bool
    let isUnilateral: Bool
    let stabilityDemand: Int // 1 (stable) → 3 (high balance)
    let jointLoad: Int // 1 (low) → 3 (high)
}

struct MovementProfiles {
    static func profile(for pattern: MovementPattern) -> MovementProfile {
        switch pattern {
        case .push:
            return MovementProfile(pattern: .push, isCompound: true, isUnilateral: false, stabilityDemand: 2, jointLoad: 2)
        case .pull:
            return MovementProfile(pattern: .pull, isCompound: true, isUnilateral: false, stabilityDemand: 2, jointLoad: 2)
        case .hinge:
            return MovementProfile(pattern: .hinge, isCompound: true, isUnilateral: false, stabilityDemand: 2, jointLoad: 3)
        case .squat:
            return MovementProfile(pattern: .squat, isCompound: true, isUnilateral: false, stabilityDemand: 2, jointLoad: 3)
        case .lunge:
            return MovementProfile(pattern: .lunge, isCompound: true, isUnilateral: true, stabilityDemand: 3, jointLoad: 3)
        case .rotation:
            return MovementProfile(pattern: .rotation, isCompound: false, isUnilateral: true, stabilityDemand: 2, jointLoad: 1)
        case .core:
            return MovementProfile(pattern: .core, isCompound: false, isUnilateral: false, stabilityDemand: 2, jointLoad: 1)
        case .mobility:
            return MovementProfile(pattern: .mobility, isCompound: false, isUnilateral: false, stabilityDemand: 1, jointLoad: 1)
        case .rehab:
            return MovementProfile(pattern: .rehab, isCompound: false, isUnilateral: false, stabilityDemand: 1, jointLoad: 1)
        }
    }
}
