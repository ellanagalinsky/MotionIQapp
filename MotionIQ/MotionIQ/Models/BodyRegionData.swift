import Foundation

/// Pre-defined polygon regions for the body map diagrams.
/// Regions map to injury-relevant body locations. All coordinates
/// are normalized to a 0–1 space matching the imageRect used in
/// BodySelectionView.
///
/// FRONT image is 2000×2737 — coordinates map directly.
/// BACK image is 580×1000 (aspect 0.58) displayed in a 0.73-aspect
/// container via scaledToFit, so the image content spans roughly
/// x=0.10–0.90 in the coordinate space. Back region x-coordinates
/// account for this offset.
enum BodyRegionData {

    // MARK: - Front Regions (20 total — 10 per side)

    static let frontRegions: [TappableBodyRegion] = [

        // ── Left side (body's left, image left) ──

        TappableBodyRegion(
            name: "Left Shoulder",
            muscle: .shoulders,
            // Anchored over the left deltoid: pulled inward from the silhouette
            // edge and dropped so the marker center lands on muscle,
            // not on empty space outside the body.
            points: [
                CGPoint(x: 0.33, y: 0.18),
                CGPoint(x: 0.41, y: 0.18),
                CGPoint(x: 0.42, y: 0.22),
                CGPoint(x: 0.38, y: 0.25),
                CGPoint(x: 0.33, y: 0.22)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Pec",
            muscle: .chest,
            points: [
                CGPoint(x: 0.37, y: 0.21),
                CGPoint(x: 0.49, y: 0.21),
                CGPoint(x: 0.49, y: 0.27),
                CGPoint(x: 0.37, y: 0.27)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Elbow",
            muscle: .biceps,
            points: [
                CGPoint(x: 0.20, y: 0.29),
                CGPoint(x: 0.27, y: 0.29),
                CGPoint(x: 0.27, y: 0.34),
                CGPoint(x: 0.20, y: 0.34)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Wrist",
            muscle: .forearms,
            points: [
                CGPoint(x: 0.14, y: 0.42),
                CGPoint(x: 0.21, y: 0.42),
                CGPoint(x: 0.20, y: 0.46),
                CGPoint(x: 0.13, y: 0.46)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Abdomen",
            muscle: .obliques,
            points: [
                CGPoint(x: 0.39, y: 0.28),
                CGPoint(x: 0.49, y: 0.28),
                CGPoint(x: 0.49, y: 0.40),
                CGPoint(x: 0.39, y: 0.40)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Hip",
            muscle: .hipFlexors,
            points: [
                CGPoint(x: 0.35, y: 0.41),
                CGPoint(x: 0.49, y: 0.41),
                CGPoint(x: 0.49, y: 0.47),
                CGPoint(x: 0.34, y: 0.47)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Knee",
            muscle: .quadriceps,
            points: [
                CGPoint(x: 0.38, y: 0.65),
                CGPoint(x: 0.47, y: 0.65),
                CGPoint(x: 0.47, y: 0.71),
                CGPoint(x: 0.38, y: 0.71)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Shin",
            muscle: .tibialis,
            points: [
                CGPoint(x: 0.38, y: 0.72),
                CGPoint(x: 0.46, y: 0.72),
                CGPoint(x: 0.46, y: 0.82),
                CGPoint(x: 0.38, y: 0.82)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Ankle",
            muscle: .calves,
            // Pulled inward toward centerline and dropped lower so the
            // marker sits over the ankle joint, not the lower calf.
            points: [
                CGPoint(x: 0.41, y: 0.87),
                CGPoint(x: 0.46, y: 0.87),
                CGPoint(x: 0.46, y: 0.92),
                CGPoint(x: 0.41, y: 0.92)
            ],
            side: .front,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Foot",
            muscle: .tibialis,
            // Pulled inward and pushed all the way down to where the foot
            // actually sits on the body image.
            points: [
                CGPoint(x: 0.37, y: 0.92),
                CGPoint(x: 0.46, y: 0.92),
                CGPoint(x: 0.46, y: 0.99),
                CGPoint(x: 0.36, y: 0.99)
            ],
            side: .front,
            bodySide: .left
        ),

        // ── Right side (body's right, image right) ──

        TappableBodyRegion(
            name: "Right Shoulder",
            muscle: .shoulders,
            // Mirror of the left: anchored over the right deltoid, pulled
            // inward and dropped so the marker sits on muscle.
            points: [
                CGPoint(x: 0.59, y: 0.18),
                CGPoint(x: 0.67, y: 0.18),
                CGPoint(x: 0.67, y: 0.22),
                CGPoint(x: 0.62, y: 0.25),
                CGPoint(x: 0.58, y: 0.22)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Pec",
            muscle: .chest,
            points: [
                CGPoint(x: 0.51, y: 0.21),
                CGPoint(x: 0.63, y: 0.21),
                CGPoint(x: 0.63, y: 0.27),
                CGPoint(x: 0.51, y: 0.27)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Elbow",
            muscle: .biceps,
            points: [
                CGPoint(x: 0.73, y: 0.29),
                CGPoint(x: 0.80, y: 0.29),
                CGPoint(x: 0.80, y: 0.34),
                CGPoint(x: 0.73, y: 0.34)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Wrist",
            muscle: .forearms,
            points: [
                CGPoint(x: 0.79, y: 0.42),
                CGPoint(x: 0.86, y: 0.42),
                CGPoint(x: 0.87, y: 0.46),
                CGPoint(x: 0.80, y: 0.46)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Abdomen",
            muscle: .obliques,
            points: [
                CGPoint(x: 0.51, y: 0.28),
                CGPoint(x: 0.61, y: 0.28),
                CGPoint(x: 0.61, y: 0.40),
                CGPoint(x: 0.51, y: 0.40)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Hip",
            muscle: .hipFlexors,
            points: [
                CGPoint(x: 0.51, y: 0.41),
                CGPoint(x: 0.65, y: 0.41),
                CGPoint(x: 0.66, y: 0.47),
                CGPoint(x: 0.51, y: 0.47)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Knee",
            muscle: .quadriceps,
            points: [
                CGPoint(x: 0.53, y: 0.65),
                CGPoint(x: 0.62, y: 0.65),
                CGPoint(x: 0.62, y: 0.71),
                CGPoint(x: 0.53, y: 0.71)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Shin",
            muscle: .tibialis,
            points: [
                CGPoint(x: 0.54, y: 0.72),
                CGPoint(x: 0.62, y: 0.72),
                CGPoint(x: 0.62, y: 0.82),
                CGPoint(x: 0.54, y: 0.82)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Ankle",
            muscle: .calves,
            // Mirror of left ankle: pulled inward + dropped lower onto the joint.
            points: [
                CGPoint(x: 0.54, y: 0.87),
                CGPoint(x: 0.59, y: 0.87),
                CGPoint(x: 0.59, y: 0.92),
                CGPoint(x: 0.54, y: 0.92)
            ],
            side: .front,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Foot",
            muscle: .tibialis,
            // Mirror of left foot: pulled inward and pushed all the way down.
            points: [
                CGPoint(x: 0.54, y: 0.92),
                CGPoint(x: 0.63, y: 0.92),
                CGPoint(x: 0.63, y: 0.99),
                CGPoint(x: 0.54, y: 0.99)
            ],
            side: .front,
            bodySide: .right
        ),
    ]

    // MARK: - Back Regions (14 total — 7 per side)
    // X coordinates offset for 580×1000 image in 0.73-aspect container:
    // polygon_x = 0.10 + image_x × 0.80

    static let backRegions: [TappableBodyRegion] = [

        // ── Left side ──

        TappableBodyRegion(
            name: "Left Cervical Spine",
            muscle: .neck,
            points: [
                CGPoint(x: 0.42, y: 0.18),
                CGPoint(x: 0.50, y: 0.18),
                CGPoint(x: 0.50, y: 0.28),
                CGPoint(x: 0.42, y: 0.28)
            ],
            side: .back,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Trap",
            muscle: .traps,
            points: [
                CGPoint(x: 0.37, y: 0.14),
                CGPoint(x: 0.46, y: 0.14),
                CGPoint(x: 0.46, y: 0.18),
                CGPoint(x: 0.37, y: 0.18)
            ],
            side: .back,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Elbow",
            muscle: .triceps,
            points: [
                CGPoint(x: 0.32, y: 0.32),
                CGPoint(x: 0.38, y: 0.32),
                CGPoint(x: 0.38, y: 0.37),
                CGPoint(x: 0.32, y: 0.37)
            ],
            side: .back,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Wrist",
            muscle: .forearms,
            points: [
                CGPoint(x: 0.29, y: 0.43),
                CGPoint(x: 0.35, y: 0.43),
                CGPoint(x: 0.35, y: 0.47),
                CGPoint(x: 0.29, y: 0.47)
            ],
            side: .back,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Lumbar Spine",
            muscle: .lowerBack,
            points: [
                CGPoint(x: 0.42, y: 0.33),
                CGPoint(x: 0.50, y: 0.33),
                CGPoint(x: 0.50, y: 0.42),
                CGPoint(x: 0.42, y: 0.42)
            ],
            side: .back,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Glute",
            muscle: .glutes,
            points: [
                CGPoint(x: 0.37, y: 0.43),
                CGPoint(x: 0.50, y: 0.43),
                CGPoint(x: 0.49, y: 0.52),
                CGPoint(x: 0.36, y: 0.52)
            ],
            side: .back,
            bodySide: .left
        ),

        TappableBodyRegion(
            name: "Left Calf",
            muscle: .calves,
            points: [
                CGPoint(x: 0.39, y: 0.69),
                CGPoint(x: 0.47, y: 0.69),
                CGPoint(x: 0.47, y: 0.83),
                CGPoint(x: 0.39, y: 0.83)
            ],
            side: .back,
            bodySide: .left
        ),

        // ── Right side ──

        TappableBodyRegion(
            name: "Right Cervical Spine",
            muscle: .neck,
            points: [
                CGPoint(x: 0.50, y: 0.18),
                CGPoint(x: 0.58, y: 0.18),
                CGPoint(x: 0.58, y: 0.28),
                CGPoint(x: 0.50, y: 0.28)
            ],
            side: .back,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Trap",
            muscle: .traps,
            points: [
                CGPoint(x: 0.54, y: 0.14),
                CGPoint(x: 0.63, y: 0.14),
                CGPoint(x: 0.63, y: 0.18),
                CGPoint(x: 0.54, y: 0.18)
            ],
            side: .back,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Elbow",
            muscle: .triceps,
            points: [
                CGPoint(x: 0.62, y: 0.32),
                CGPoint(x: 0.68, y: 0.32),
                CGPoint(x: 0.68, y: 0.37),
                CGPoint(x: 0.62, y: 0.37)
            ],
            side: .back,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Wrist",
            muscle: .forearms,
            points: [
                CGPoint(x: 0.65, y: 0.43),
                CGPoint(x: 0.71, y: 0.43),
                CGPoint(x: 0.71, y: 0.47),
                CGPoint(x: 0.65, y: 0.47)
            ],
            side: .back,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Lumbar Spine",
            muscle: .lowerBack,
            points: [
                CGPoint(x: 0.50, y: 0.33),
                CGPoint(x: 0.58, y: 0.33),
                CGPoint(x: 0.58, y: 0.42),
                CGPoint(x: 0.50, y: 0.42)
            ],
            side: .back,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Glute",
            muscle: .glutes,
            points: [
                CGPoint(x: 0.50, y: 0.43),
                CGPoint(x: 0.63, y: 0.43),
                CGPoint(x: 0.64, y: 0.52),
                CGPoint(x: 0.51, y: 0.52)
            ],
            side: .back,
            bodySide: .right
        ),

        TappableBodyRegion(
            name: "Right Calf",
            muscle: .calves,
            points: [
                CGPoint(x: 0.53, y: 0.69),
                CGPoint(x: 0.61, y: 0.69),
                CGPoint(x: 0.61, y: 0.83),
                CGPoint(x: 0.53, y: 0.83)
            ],
            side: .back,
            bodySide: .right
        ),
    ]
}
