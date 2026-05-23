import Foundation

/// Pre-defined polygon regions for the body map diagrams.
/// All coordinates are normalized to a 0–1 space.
enum BodyRegionData {

    // MARK: - Front Regions

    static let frontRegions: [TappableBodyRegion] = [
        // Left Shoulder — rounded deltoid cap
        TappableBodyRegion(
            name: "Left Shoulder",
            muscle: .shoulders,
            points: [
                CGPoint(x: 0.25, y: 0.13),
                CGPoint(x: 0.33, y: 0.12),
                CGPoint(x: 0.34, y: 0.17),
                CGPoint(x: 0.33, y: 0.21),
                CGPoint(x: 0.27, y: 0.23),
                CGPoint(x: 0.21, y: 0.19)
            ],
            side: .front,
            bodySide: .left
        ),

        // Right Shoulder — mirrored deltoid cap
        TappableBodyRegion(
            name: "Right Shoulder",
            muscle: .shoulders,
            points: [
                CGPoint(x: 0.67, y: 0.12),
                CGPoint(x: 0.75, y: 0.13),
                CGPoint(x: 0.79, y: 0.19),
                CGPoint(x: 0.73, y: 0.23),
                CGPoint(x: 0.67, y: 0.21),
                CGPoint(x: 0.66, y: 0.17)
            ],
            side: .front,
            bodySide: .right
        ),

        // Chest — pectoral shelf with curved lower edge
        TappableBodyRegion(
            name: "Chest",
            muscle: .chest,
            points: [
                CGPoint(x: 0.35, y: 0.17),
                CGPoint(x: 0.50, y: 0.16),
                CGPoint(x: 0.65, y: 0.17),
                CGPoint(x: 0.64, y: 0.27),
                CGPoint(x: 0.50, y: 0.29),
                CGPoint(x: 0.36, y: 0.27)
            ],
            side: .front
        ),

        // Left Bicep — tapered upper arm
        TappableBodyRegion(
            name: "Left Biceps",
            muscle: .biceps,
            points: [
                CGPoint(x: 0.20, y: 0.22),
                CGPoint(x: 0.27, y: 0.21),
                CGPoint(x: 0.28, y: 0.27),
                CGPoint(x: 0.26, y: 0.34),
                CGPoint(x: 0.22, y: 0.35),
                CGPoint(x: 0.18, y: 0.29)
            ],
            side: .front,
            bodySide: .left
        ),

        // Right Bicep — mirrored tapered upper arm
        TappableBodyRegion(
            name: "Right Biceps",
            muscle: .biceps,
            points: [
                CGPoint(x: 0.73, y: 0.21),
                CGPoint(x: 0.80, y: 0.22),
                CGPoint(x: 0.82, y: 0.29),
                CGPoint(x: 0.78, y: 0.35),
                CGPoint(x: 0.74, y: 0.34),
                CGPoint(x: 0.72, y: 0.27)
            ],
            side: .front,
            bodySide: .right
        ),

        // Left Forearm — tapered toward wrist
        TappableBodyRegion(
            name: "Left Forearms",
            muscle: .forearms,
            points: [
                CGPoint(x: 0.17, y: 0.36),
                CGPoint(x: 0.23, y: 0.35),
                CGPoint(x: 0.22, y: 0.41),
                CGPoint(x: 0.19, y: 0.47),
                CGPoint(x: 0.14, y: 0.46),
                CGPoint(x: 0.14, y: 0.40)
            ],
            side: .front,
            bodySide: .left
        ),

        // Right Forearm — mirrored taper
        TappableBodyRegion(
            name: "Right Forearms",
            muscle: .forearms,
            points: [
                CGPoint(x: 0.77, y: 0.35),
                CGPoint(x: 0.83, y: 0.36),
                CGPoint(x: 0.86, y: 0.40),
                CGPoint(x: 0.86, y: 0.46),
                CGPoint(x: 0.81, y: 0.47),
                CGPoint(x: 0.78, y: 0.41)
            ],
            side: .front,
            bodySide: .right
        ),

        // Abs — slight hourglass taper through waist
        TappableBodyRegion(
            name: "Abs",
            muscle: .core,
            points: [
                CGPoint(x: 0.41, y: 0.29),
                CGPoint(x: 0.59, y: 0.29),
                CGPoint(x: 0.58, y: 0.35),
                CGPoint(x: 0.57, y: 0.43),
                CGPoint(x: 0.50, y: 0.44),
                CGPoint(x: 0.43, y: 0.43),
                CGPoint(x: 0.42, y: 0.35)
            ],
            side: .front
        ),

        // Hip Flexors — V-shaped band below abs
        TappableBodyRegion(
            name: "Hip Flexors",
            muscle: .hipFlexors,
            points: [
                CGPoint(x: 0.36, y: 0.44),
                CGPoint(x: 0.43, y: 0.43),
                CGPoint(x: 0.50, y: 0.44),
                CGPoint(x: 0.57, y: 0.43),
                CGPoint(x: 0.64, y: 0.44),
                CGPoint(x: 0.64, y: 0.49),
                CGPoint(x: 0.36, y: 0.49)
            ],
            side: .front
        ),

        // Left Quad — tapered thigh following leg contour
        TappableBodyRegion(
            name: "Left Quads",
            muscle: .quadriceps,
            points: [
                CGPoint(x: 0.36, y: 0.50),
                CGPoint(x: 0.48, y: 0.50),
                CGPoint(x: 0.47, y: 0.57),
                CGPoint(x: 0.46, y: 0.65),
                CGPoint(x: 0.43, y: 0.68),
                CGPoint(x: 0.35, y: 0.66),
                CGPoint(x: 0.33, y: 0.57)
            ],
            side: .front,
            bodySide: .left
        ),

        // Right Quad — mirrored thigh
        TappableBodyRegion(
            name: "Right Quads",
            muscle: .quadriceps,
            points: [
                CGPoint(x: 0.52, y: 0.50),
                CGPoint(x: 0.64, y: 0.50),
                CGPoint(x: 0.67, y: 0.57),
                CGPoint(x: 0.65, y: 0.66),
                CGPoint(x: 0.57, y: 0.68),
                CGPoint(x: 0.54, y: 0.65),
                CGPoint(x: 0.53, y: 0.57)
            ],
            side: .front,
            bodySide: .right
        )
    ]

    // MARK: - Back Regions

    static let backRegions: [TappableBodyRegion] = [
        // Upper Back — trapezoid spanning shoulder blades
        TappableBodyRegion(
            name: "Upper Back",
            muscle: .upperBack,
            points: [
                CGPoint(x: 0.37, y: 0.14),
                CGPoint(x: 0.50, y: 0.13),
                CGPoint(x: 0.63, y: 0.14),
                CGPoint(x: 0.62, y: 0.22),
                CGPoint(x: 0.50, y: 0.24),
                CGPoint(x: 0.38, y: 0.22)
            ],
            side: .back
        ),

        // Left Lat — wing shape following torso taper
        TappableBodyRegion(
            name: "Left Lat",
            muscle: .lats,
            points: [
                CGPoint(x: 0.28, y: 0.20),
                CGPoint(x: 0.37, y: 0.18),
                CGPoint(x: 0.39, y: 0.26),
                CGPoint(x: 0.40, y: 0.34),
                CGPoint(x: 0.36, y: 0.37),
                CGPoint(x: 0.30, y: 0.34)
            ],
            side: .back,
            bodySide: .left
        ),

        // Right Lat — mirrored wing shape
        TappableBodyRegion(
            name: "Right Lat",
            muscle: .lats,
            points: [
                CGPoint(x: 0.63, y: 0.18),
                CGPoint(x: 0.72, y: 0.20),
                CGPoint(x: 0.70, y: 0.34),
                CGPoint(x: 0.64, y: 0.37),
                CGPoint(x: 0.60, y: 0.34),
                CGPoint(x: 0.61, y: 0.26)
            ],
            side: .back,
            bodySide: .right
        ),

        // Lower Back — inward curve at lumbar
        TappableBodyRegion(
            name: "Lower Back",
            muscle: .lowerBack,
            points: [
                CGPoint(x: 0.40, y: 0.33),
                CGPoint(x: 0.50, y: 0.32),
                CGPoint(x: 0.60, y: 0.33),
                CGPoint(x: 0.59, y: 0.39),
                CGPoint(x: 0.57, y: 0.43),
                CGPoint(x: 0.43, y: 0.43),
                CGPoint(x: 0.41, y: 0.39)
            ],
            side: .back
        ),

        // Left Tricep — back of left upper arm
        TappableBodyRegion(
            name: "Left Triceps",
            muscle: .triceps,
            points: [
                CGPoint(x: 0.20, y: 0.22),
                CGPoint(x: 0.27, y: 0.21),
                CGPoint(x: 0.28, y: 0.27),
                CGPoint(x: 0.26, y: 0.34),
                CGPoint(x: 0.22, y: 0.35),
                CGPoint(x: 0.18, y: 0.29)
            ],
            side: .back,
            bodySide: .left
        ),

        // Right Tricep — back of right upper arm
        TappableBodyRegion(
            name: "Right Triceps",
            muscle: .triceps,
            points: [
                CGPoint(x: 0.73, y: 0.21),
                CGPoint(x: 0.80, y: 0.22),
                CGPoint(x: 0.82, y: 0.29),
                CGPoint(x: 0.78, y: 0.35),
                CGPoint(x: 0.74, y: 0.34),
                CGPoint(x: 0.72, y: 0.27)
            ],
            side: .back,
            bodySide: .right
        ),

        // Glutes — rounded bottom, separated from lower back
        TappableBodyRegion(
            name: "Glutes",
            muscle: .glutes,
            points: [
                CGPoint(x: 0.35, y: 0.44),
                CGPoint(x: 0.43, y: 0.43),
                CGPoint(x: 0.50, y: 0.45),
                CGPoint(x: 0.57, y: 0.43),
                CGPoint(x: 0.65, y: 0.44),
                CGPoint(x: 0.64, y: 0.52),
                CGPoint(x: 0.50, y: 0.53),
                CGPoint(x: 0.36, y: 0.52)
            ],
            side: .back
        ),

        // Left Hamstring — tapered down the back of thigh
        TappableBodyRegion(
            name: "Left Hamstrings",
            muscle: .hamstrings,
            points: [
                CGPoint(x: 0.36, y: 0.53),
                CGPoint(x: 0.48, y: 0.53),
                CGPoint(x: 0.47, y: 0.60),
                CGPoint(x: 0.46, y: 0.67),
                CGPoint(x: 0.43, y: 0.69),
                CGPoint(x: 0.35, y: 0.67),
                CGPoint(x: 0.33, y: 0.60)
            ],
            side: .back,
            bodySide: .left
        ),

        // Right Hamstring — mirrored thigh taper
        TappableBodyRegion(
            name: "Right Hamstrings",
            muscle: .hamstrings,
            points: [
                CGPoint(x: 0.52, y: 0.53),
                CGPoint(x: 0.64, y: 0.53),
                CGPoint(x: 0.67, y: 0.60),
                CGPoint(x: 0.65, y: 0.67),
                CGPoint(x: 0.57, y: 0.69),
                CGPoint(x: 0.54, y: 0.67),
                CGPoint(x: 0.53, y: 0.60)
            ],
            side: .back,
            bodySide: .right
        ),

        // Left Calf — diamond shape for gastrocnemius
        TappableBodyRegion(
            name: "Left Calves",
            muscle: .calves,
            points: [
                CGPoint(x: 0.35, y: 0.70),
                CGPoint(x: 0.44, y: 0.70),
                CGPoint(x: 0.45, y: 0.76),
                CGPoint(x: 0.43, y: 0.84),
                CGPoint(x: 0.38, y: 0.85),
                CGPoint(x: 0.34, y: 0.77)
            ],
            side: .back,
            bodySide: .left
        ),

        // Right Calf — mirrored diamond
        TappableBodyRegion(
            name: "Right Calves",
            muscle: .calves,
            points: [
                CGPoint(x: 0.56, y: 0.70),
                CGPoint(x: 0.65, y: 0.70),
                CGPoint(x: 0.66, y: 0.77),
                CGPoint(x: 0.62, y: 0.85),
                CGPoint(x: 0.57, y: 0.84),
                CGPoint(x: 0.55, y: 0.76)
            ],
            side: .back,
            bodySide: .right
        )
    ]
}
