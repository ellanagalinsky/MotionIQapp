import Foundation

/// A polygon zone on the body diagram that the user can tap.
/// Points are normalized to a 0–1 coordinate space so the shape
/// scales to any diagram size. Each region maps to a single
/// `MuscleGroup` and indicates which body side it belongs to.
struct TappableBodyRegion: Identifiable {
    let id: UUID
    let name: String
    let muscle: MuscleGroup
    /// Normalized polygon vertices (0–1) defining the tappable area.
    let points: [CGPoint]
    /// Which diagram this region appears on.
    let side: DiagramSide
    /// Body laterality — left, right, or both (midline).
    let bodySide: BodySide

    init(
        id: UUID = UUID(),
        name: String,
        muscle: MuscleGroup,
        points: [CGPoint],
        side: DiagramSide,
        bodySide: BodySide = .both
    ) {
        self.id = id
        self.name = name
        self.muscle = muscle
        self.points = points
        self.side = side
        self.bodySide = bodySide
    }

    /// Which body diagram the region belongs to.
    enum DiagramSide: String, CaseIterable {
        case front
        case back
    }

    var bodyPart: BodyPart {
        let isLeft = bodySide == .left
        let n = name.lowercased()
        if n.contains("shoulder") { return isLeft ? .shoulderLeft : .shoulderRight }
        if n.contains("pec") { return .chest }
        if n.contains("elbow") { return isLeft ? .elbowLeft : .elbowRight }
        if n.contains("wrist") { return isLeft ? .wristHandLeft : .wristHandRight }
        if n.contains("abdomen") { return .coreAbs }
        if n.contains("hip") { return isLeft ? .hipLeft : .hipRight }
        if n.contains("knee") { return isLeft ? .kneeLeft : .kneeRight }
        if n.contains("shin") { return isLeft ? .lowerLegLeft : .lowerLegRight }
        if n.contains("ankle") { return isLeft ? .ankleFootLeft : .ankleFootRight }
        if n.contains("foot") { return isLeft ? .ankleFootLeft : .ankleFootRight }
        if n.contains("cervical") { return isLeft ? .cervicalSpineLeft : .cervicalSpineRight }
        if n.contains("trap") { return isLeft ? .shoulderLeft : .shoulderRight }
        if n.contains("lumbar") { return .lowerBack }
        if n.contains("glute") { return isLeft ? .hipLeft : .hipRight }
        if n.contains("calf") { return isLeft ? .lowerLegLeft : .lowerLegRight }
        if n.contains("bicep") { return isLeft ? .upperArmLeft : .upperArmRight }
        if n.contains("tricep") { return isLeft ? .upperArmLeft : .upperArmRight }
        if n.contains("forearm") { return isLeft ? .forearmLeft : .forearmRight }
        if n.contains("lat") { return .upperBack }
        if n.contains("back") { return .upperBack }
        if n.contains("hamstring") { return isLeft ? .upperLegLeft : .upperLegRight }
        if n.contains("quad") { return isLeft ? .upperLegLeft : .upperLegRight }
        if n.contains("chest") { return .chest }
        if n.contains("core") { return .coreAbs }
        return .chest
    }

    /// Returns true if the given normalized point falls inside this region's polygon.
    func contains(_ point: CGPoint) -> Bool {
        guard points.count >= 3 else { return false }

        // Ray-casting algorithm
        var inside = false
        var j = points.count - 1
        for i in 0..<points.count {
            let pi = points[i]
            let pj = points[j]

            if (pi.y > point.y) != (pj.y > point.y),
               point.x < (pj.x - pi.x) * (point.y - pi.y) / (pj.y - pi.y) + pi.x {
                inside.toggle()
            }
            j = i
        }
        return inside
    }
}

// MARK: - Front Regions

extension TappableBodyRegion {

    static let frontRegions: [TappableBodyRegion] = [
        // Head & Neck
        TappableBodyRegion(name: "Head & Neck", muscle: .traps, points: [
            CGPoint(x: 0.42, y: 0.00), CGPoint(x: 0.58, y: 0.00),
            CGPoint(x: 0.60, y: 0.08), CGPoint(x: 0.56, y: 0.12),
            CGPoint(x: 0.44, y: 0.12), CGPoint(x: 0.40, y: 0.08)
        ], side: .front),

        // Left Shoulder
        TappableBodyRegion(name: "Left Shoulder", muscle: .shoulders, points: [
            CGPoint(x: 0.28, y: 0.13), CGPoint(x: 0.40, y: 0.13),
            CGPoint(x: 0.38, y: 0.20), CGPoint(x: 0.26, y: 0.20)
        ], side: .front),

        // Right Shoulder
        TappableBodyRegion(name: "Right Shoulder", muscle: .shoulders, points: [
            CGPoint(x: 0.60, y: 0.13), CGPoint(x: 0.72, y: 0.13),
            CGPoint(x: 0.74, y: 0.20), CGPoint(x: 0.62, y: 0.20)
        ], side: .front),

        // Chest
        TappableBodyRegion(name: "Chest", muscle: .chest, points: [
            CGPoint(x: 0.38, y: 0.16), CGPoint(x: 0.62, y: 0.16),
            CGPoint(x: 0.62, y: 0.28), CGPoint(x: 0.38, y: 0.28)
        ], side: .front),

        // Core / Abs
        TappableBodyRegion(name: "Core / Abs", muscle: .core, points: [
            CGPoint(x: 0.40, y: 0.28), CGPoint(x: 0.60, y: 0.28),
            CGPoint(x: 0.58, y: 0.42), CGPoint(x: 0.42, y: 0.42)
        ], side: .front),

        // Left Bicep
        TappableBodyRegion(name: "Left Bicep", muscle: .biceps, points: [
            CGPoint(x: 0.20, y: 0.20), CGPoint(x: 0.30, y: 0.20),
            CGPoint(x: 0.28, y: 0.34), CGPoint(x: 0.18, y: 0.34)
        ], side: .front),

        // Right Bicep
        TappableBodyRegion(name: "Right Bicep", muscle: .biceps, points: [
            CGPoint(x: 0.70, y: 0.20), CGPoint(x: 0.80, y: 0.20),
            CGPoint(x: 0.82, y: 0.34), CGPoint(x: 0.72, y: 0.34)
        ], side: .front),

        // Left Forearm
        TappableBodyRegion(name: "Left Forearm", muscle: .forearms, points: [
            CGPoint(x: 0.16, y: 0.34), CGPoint(x: 0.26, y: 0.34),
            CGPoint(x: 0.22, y: 0.48), CGPoint(x: 0.12, y: 0.48)
        ], side: .front),

        // Right Forearm
        TappableBodyRegion(name: "Right Forearm", muscle: .forearms, points: [
            CGPoint(x: 0.74, y: 0.34), CGPoint(x: 0.84, y: 0.34),
            CGPoint(x: 0.88, y: 0.48), CGPoint(x: 0.78, y: 0.48)
        ], side: .front),

        // Left Quad
        TappableBodyRegion(name: "Left Quad", muscle: .quadriceps, points: [
            CGPoint(x: 0.36, y: 0.42), CGPoint(x: 0.48, y: 0.42),
            CGPoint(x: 0.46, y: 0.62), CGPoint(x: 0.34, y: 0.62)
        ], side: .front),

        // Right Quad
        TappableBodyRegion(name: "Right Quad", muscle: .quadriceps, points: [
            CGPoint(x: 0.52, y: 0.42), CGPoint(x: 0.64, y: 0.42),
            CGPoint(x: 0.66, y: 0.62), CGPoint(x: 0.54, y: 0.62)
        ], side: .front),

        // Left Shin
        TappableBodyRegion(name: "Left Shin", muscle: .tibialis, points: [
            CGPoint(x: 0.34, y: 0.64), CGPoint(x: 0.46, y: 0.64),
            CGPoint(x: 0.44, y: 0.84), CGPoint(x: 0.36, y: 0.84)
        ], side: .front),

        // Right Shin
        TappableBodyRegion(name: "Right Shin", muscle: .tibialis, points: [
            CGPoint(x: 0.54, y: 0.64), CGPoint(x: 0.66, y: 0.64),
            CGPoint(x: 0.64, y: 0.84), CGPoint(x: 0.56, y: 0.84)
        ], side: .front)
    ]
}

// MARK: - Back Regions

extension TappableBodyRegion {

    static let backRegions: [TappableBodyRegion] = [
        // Traps
        TappableBodyRegion(name: "Traps", muscle: .traps, points: [
            CGPoint(x: 0.38, y: 0.12), CGPoint(x: 0.62, y: 0.12),
            CGPoint(x: 0.60, y: 0.18), CGPoint(x: 0.40, y: 0.18)
        ], side: .back),

        // Upper Back
        TappableBodyRegion(name: "Upper Back", muscle: .upperBack, points: [
            CGPoint(x: 0.36, y: 0.18), CGPoint(x: 0.64, y: 0.18),
            CGPoint(x: 0.62, y: 0.30), CGPoint(x: 0.38, y: 0.30)
        ], side: .back),

        // Lats (Left)
        TappableBodyRegion(name: "Left Lat", muscle: .lats, points: [
            CGPoint(x: 0.28, y: 0.20), CGPoint(x: 0.38, y: 0.20),
            CGPoint(x: 0.38, y: 0.34), CGPoint(x: 0.32, y: 0.34)
        ], side: .back),

        // Lats (Right)
        TappableBodyRegion(name: "Right Lat", muscle: .lats, points: [
            CGPoint(x: 0.62, y: 0.20), CGPoint(x: 0.72, y: 0.20),
            CGPoint(x: 0.68, y: 0.34), CGPoint(x: 0.62, y: 0.34)
        ], side: .back),

        // Lower Back
        TappableBodyRegion(name: "Lower Back", muscle: .lowerBack, points: [
            CGPoint(x: 0.40, y: 0.30), CGPoint(x: 0.60, y: 0.30),
            CGPoint(x: 0.58, y: 0.42), CGPoint(x: 0.42, y: 0.42)
        ], side: .back),

        // Left Tricep
        TappableBodyRegion(name: "Left Tricep", muscle: .triceps, points: [
            CGPoint(x: 0.18, y: 0.20), CGPoint(x: 0.28, y: 0.20),
            CGPoint(x: 0.26, y: 0.34), CGPoint(x: 0.16, y: 0.34)
        ], side: .back),

        // Right Tricep
        TappableBodyRegion(name: "Right Tricep", muscle: .triceps, points: [
            CGPoint(x: 0.72, y: 0.20), CGPoint(x: 0.82, y: 0.20),
            CGPoint(x: 0.84, y: 0.34), CGPoint(x: 0.74, y: 0.34)
        ], side: .back),

        // Left Glute
        TappableBodyRegion(name: "Left Glute", muscle: .glutes, points: [
            CGPoint(x: 0.36, y: 0.42), CGPoint(x: 0.50, y: 0.42),
            CGPoint(x: 0.48, y: 0.52), CGPoint(x: 0.34, y: 0.52)
        ], side: .back),

        // Right Glute
        TappableBodyRegion(name: "Right Glute", muscle: .glutes, points: [
            CGPoint(x: 0.50, y: 0.42), CGPoint(x: 0.64, y: 0.42),
            CGPoint(x: 0.66, y: 0.52), CGPoint(x: 0.52, y: 0.52)
        ], side: .back),

        // Left Hamstring
        TappableBodyRegion(name: "Left Hamstring", muscle: .hamstrings, points: [
            CGPoint(x: 0.34, y: 0.52), CGPoint(x: 0.48, y: 0.52),
            CGPoint(x: 0.46, y: 0.68), CGPoint(x: 0.34, y: 0.68)
        ], side: .back),

        // Right Hamstring
        TappableBodyRegion(name: "Right Hamstring", muscle: .hamstrings, points: [
            CGPoint(x: 0.52, y: 0.52), CGPoint(x: 0.66, y: 0.52),
            CGPoint(x: 0.66, y: 0.68), CGPoint(x: 0.54, y: 0.68)
        ], side: .back),

        // Left Calf
        TappableBodyRegion(name: "Left Calf", muscle: .calves, points: [
            CGPoint(x: 0.34, y: 0.68), CGPoint(x: 0.46, y: 0.68),
            CGPoint(x: 0.44, y: 0.86), CGPoint(x: 0.36, y: 0.86)
        ], side: .back),

        // Right Calf
        TappableBodyRegion(name: "Right Calf", muscle: .calves, points: [
            CGPoint(x: 0.54, y: 0.68), CGPoint(x: 0.66, y: 0.68),
            CGPoint(x: 0.64, y: 0.86), CGPoint(x: 0.56, y: 0.86)
        ], side: .back)
    ]
}

// MARK: - Lookup

extension TappableBodyRegion {

    /// Returns the region at a normalized tap point for the given diagram side, if any.
    static func region(at point: CGPoint, side: DiagramSide) -> TappableBodyRegion? {
        let regions = side == .front ? frontRegions : backRegions
        return regions.first { $0.contains(point) }
    }
}
