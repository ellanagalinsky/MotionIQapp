import SwiftUI

// MARK: - Front Body Shape

/// A muscular human body silhouette (front view) drawn with SwiftUI Path.
/// Features thick arms with bicep bulge, wide quad-sweep legs,
/// defined chest, and a flat/straight waistband (no V-crotch).
struct FrontBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // ── Head ──
        p.addEllipse(in: CGRect(
            x: w * 0.435, y: h * 0.005,
            width: w * 0.13, height: h * 0.085
        ))

        // ── Neck (thicker for muscular look) ──
        p.move(to: CGPoint(x: w * 0.46, y: h * 0.085))
        p.addLine(to: CGPoint(x: w * 0.46, y: h * 0.115))
        p.addLine(to: CGPoint(x: w * 0.54, y: h * 0.115))
        p.addLine(to: CGPoint(x: w * 0.54, y: h * 0.085))
        p.closeSubpath()

        // ── Main body outline ──
        p.move(to: CGPoint(x: w * 0.46, y: h * 0.115))

        // Left trap → shoulder
        p.addCurve(
            to: CGPoint(x: w * 0.27, y: h * 0.15),
            control1: CGPoint(x: w * 0.38, y: h * 0.115),
            control2: CGPoint(x: w * 0.33, y: h * 0.13)
        )

        // Left deltoid cap
        p.addCurve(
            to: CGPoint(x: w * 0.23, y: h * 0.21),
            control1: CGPoint(x: w * 0.23, y: h * 0.155),
            control2: CGPoint(x: w * 0.21, y: h * 0.18)
        )

        // Left upper arm outer — bicep bulge
        p.addCurve(
            to: CGPoint(x: w * 0.19, y: h * 0.28),
            control1: CGPoint(x: w * 0.22, y: h * 0.23),
            control2: CGPoint(x: w * 0.19, y: h * 0.255)
        )

        // Bicep peak → elbow taper
        p.addCurve(
            to: CGPoint(x: w * 0.20, y: h * 0.34),
            control1: CGPoint(x: w * 0.19, y: h * 0.30),
            control2: CGPoint(x: w * 0.195, y: h * 0.325)
        )

        // Left forearm outer — wider forearm
        p.addCurve(
            to: CGPoint(x: w * 0.10, y: h * 0.42),
            control1: CGPoint(x: w * 0.18, y: h * 0.36),
            control2: CGPoint(x: w * 0.12, y: h * 0.39)
        )

        // Left wrist
        p.addCurve(
            to: CGPoint(x: w * 0.09, y: h * 0.455),
            control1: CGPoint(x: w * 0.095, y: h * 0.435),
            control2: CGPoint(x: w * 0.09, y: h * 0.445)
        )

        // Left hand
        p.addCurve(
            to: CGPoint(x: w * 0.07, y: h * 0.49),
            control1: CGPoint(x: w * 0.08, y: h * 0.465),
            control2: CGPoint(x: w * 0.07, y: h * 0.48)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.10, y: h * 0.495),
            control1: CGPoint(x: w * 0.07, y: h * 0.50),
            control2: CGPoint(x: w * 0.085, y: h * 0.50)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.125, y: h * 0.455),
            control1: CGPoint(x: w * 0.115, y: h * 0.49),
            control2: CGPoint(x: w * 0.125, y: h * 0.47)
        )

        // Left forearm inner
        p.addCurve(
            to: CGPoint(x: w * 0.22, y: h * 0.35),
            control1: CGPoint(x: w * 0.14, y: h * 0.42),
            control2: CGPoint(x: w * 0.18, y: h * 0.38)
        )

        // Left inner elbow
        p.addCurve(
            to: CGPoint(x: w * 0.24, y: h * 0.30),
            control1: CGPoint(x: w * 0.23, y: h * 0.335),
            control2: CGPoint(x: w * 0.235, y: h * 0.315)
        )

        // Left upper arm inner → armpit
        p.addCurve(
            to: CGPoint(x: w * 0.29, y: h * 0.22),
            control1: CGPoint(x: w * 0.25, y: h * 0.27),
            control2: CGPoint(x: w * 0.27, y: h * 0.24)
        )

        // Left torso — chest → oblique
        p.addCurve(
            to: CGPoint(x: w * 0.32, y: h * 0.35),
            control1: CGPoint(x: w * 0.30, y: h * 0.27),
            control2: CGPoint(x: w * 0.31, y: h * 0.32)
        )

        // Left waist
        p.addCurve(
            to: CGPoint(x: w * 0.34, y: h * 0.40),
            control1: CGPoint(x: w * 0.325, y: h * 0.37),
            control2: CGPoint(x: w * 0.335, y: h * 0.39)
        )

        // Left hip → outer thigh start
        p.addCurve(
            to: CGPoint(x: w * 0.28, y: h * 0.47),
            control1: CGPoint(x: w * 0.34, y: h * 0.42),
            control2: CGPoint(x: w * 0.30, y: h * 0.45)
        )

        // Left outer quad — WIDE muscular thigh
        p.addCurve(
            to: CGPoint(x: w * 0.27, y: h * 0.55),
            control1: CGPoint(x: w * 0.265, y: h * 0.49),
            control2: CGPoint(x: w * 0.26, y: h * 0.52)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.29, y: h * 0.63),
            control1: CGPoint(x: w * 0.275, y: h * 0.575),
            control2: CGPoint(x: w * 0.28, y: h * 0.60)
        )

        // Left knee outer
        p.addCurve(
            to: CGPoint(x: w * 0.31, y: h * 0.70),
            control1: CGPoint(x: w * 0.30, y: h * 0.655),
            control2: CGPoint(x: w * 0.305, y: h * 0.68)
        )

        // Left calf outer — muscular calf
        p.addCurve(
            to: CGPoint(x: w * 0.30, y: h * 0.77),
            control1: CGPoint(x: w * 0.315, y: h * 0.725),
            control2: CGPoint(x: w * 0.31, y: h * 0.75)
        )

        // Calf taper to ankle
        p.addCurve(
            to: CGPoint(x: w * 0.32, y: h * 0.87),
            control1: CGPoint(x: w * 0.295, y: h * 0.80),
            control2: CGPoint(x: w * 0.31, y: h * 0.845)
        )

        // Left ankle
        p.addLine(to: CGPoint(x: w * 0.325, y: h * 0.90))

        // Left foot
        p.addLine(to: CGPoint(x: w * 0.28, y: h * 0.935))
        p.addCurve(
            to: CGPoint(x: w * 0.28, y: h * 0.955),
            control1: CGPoint(x: w * 0.27, y: h * 0.94),
            control2: CGPoint(x: w * 0.27, y: h * 0.95)
        )
        p.addLine(to: CGPoint(x: w * 0.38, y: h * 0.955))
        p.addCurve(
            to: CGPoint(x: w * 0.375, y: h * 0.90),
            control1: CGPoint(x: w * 0.385, y: h * 0.945),
            control2: CGPoint(x: w * 0.38, y: h * 0.925)
        )

        // Left shin inner
        p.addCurve(
            to: CGPoint(x: w * 0.38, y: h * 0.78),
            control1: CGPoint(x: w * 0.375, y: h * 0.87),
            control2: CGPoint(x: w * 0.38, y: h * 0.82)
        )

        // Left calf inner bulge
        p.addCurve(
            to: CGPoint(x: w * 0.39, y: h * 0.70),
            control1: CGPoint(x: w * 0.385, y: h * 0.75),
            control2: CGPoint(x: w * 0.395, y: h * 0.72)
        )

        // Left knee inner
        p.addCurve(
            to: CGPoint(x: w * 0.39, y: h * 0.65),
            control1: CGPoint(x: w * 0.385, y: h * 0.685),
            control2: CGPoint(x: w * 0.385, y: h * 0.665)
        )

        // Left inner thigh — muscular / wide
        p.addCurve(
            to: CGPoint(x: w * 0.43, y: h * 0.52),
            control1: CGPoint(x: w * 0.40, y: h * 0.61),
            control2: CGPoint(x: w * 0.415, y: h * 0.56)
        )

        // ── Flat crotch (straight across, narrower) ──
        p.addLine(to: CGPoint(x: w * 0.45, y: h * 0.50))
        p.addLine(to: CGPoint(x: w * 0.55, y: h * 0.50))
        p.addLine(to: CGPoint(x: w * 0.57, y: h * 0.52))

        // Right inner thigh — muscular
        p.addCurve(
            to: CGPoint(x: w * 0.61, y: h * 0.65),
            control1: CGPoint(x: w * 0.585, y: h * 0.56),
            control2: CGPoint(x: w * 0.60, y: h * 0.61)
        )

        // Right knee inner
        p.addCurve(
            to: CGPoint(x: w * 0.61, y: h * 0.70),
            control1: CGPoint(x: w * 0.615, y: h * 0.665),
            control2: CGPoint(x: w * 0.615, y: h * 0.685)
        )

        // Right calf inner bulge
        p.addCurve(
            to: CGPoint(x: w * 0.62, y: h * 0.78),
            control1: CGPoint(x: w * 0.605, y: h * 0.72),
            control2: CGPoint(x: w * 0.615, y: h * 0.75)
        )

        // Right shin inner
        p.addCurve(
            to: CGPoint(x: w * 0.625, y: h * 0.90),
            control1: CGPoint(x: w * 0.62, y: h * 0.82),
            control2: CGPoint(x: w * 0.625, y: h * 0.87)
        )

        // Right foot
        p.addLine(to: CGPoint(x: w * 0.62, y: h * 0.955))
        p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.955))
        p.addCurve(
            to: CGPoint(x: w * 0.72, y: h * 0.935),
            control1: CGPoint(x: w * 0.73, y: h * 0.95),
            control2: CGPoint(x: w * 0.73, y: h * 0.94)
        )
        p.addLine(to: CGPoint(x: w * 0.675, y: h * 0.90))

        // Right ankle
        p.addLine(to: CGPoint(x: w * 0.68, y: h * 0.87))

        // Right calf outer taper
        p.addCurve(
            to: CGPoint(x: w * 0.70, y: h * 0.77),
            control1: CGPoint(x: w * 0.69, y: h * 0.845),
            control2: CGPoint(x: w * 0.705, y: h * 0.80)
        )

        // Right calf outer bulge
        p.addCurve(
            to: CGPoint(x: w * 0.69, y: h * 0.70),
            control1: CGPoint(x: w * 0.69, y: h * 0.75),
            control2: CGPoint(x: w * 0.695, y: h * 0.725)
        )

        // Right knee outer
        p.addCurve(
            to: CGPoint(x: w * 0.71, y: h * 0.63),
            control1: CGPoint(x: w * 0.695, y: h * 0.68),
            control2: CGPoint(x: w * 0.70, y: h * 0.655)
        )

        // Right outer quad — WIDE
        p.addCurve(
            to: CGPoint(x: w * 0.73, y: h * 0.55),
            control1: CGPoint(x: w * 0.72, y: h * 0.60),
            control2: CGPoint(x: w * 0.735, y: h * 0.575)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.72, y: h * 0.47),
            control1: CGPoint(x: w * 0.74, y: h * 0.52),
            control2: CGPoint(x: w * 0.735, y: h * 0.49)
        )

        // Right hip
        p.addCurve(
            to: CGPoint(x: w * 0.66, y: h * 0.40),
            control1: CGPoint(x: w * 0.70, y: h * 0.45),
            control2: CGPoint(x: w * 0.66, y: h * 0.42)
        )

        // Right waist
        p.addCurve(
            to: CGPoint(x: w * 0.68, y: h * 0.35),
            control1: CGPoint(x: w * 0.665, y: h * 0.39),
            control2: CGPoint(x: w * 0.675, y: h * 0.37)
        )

        // Right torso (oblique → chest)
        p.addCurve(
            to: CGPoint(x: w * 0.71, y: h * 0.22),
            control1: CGPoint(x: w * 0.69, y: h * 0.32),
            control2: CGPoint(x: w * 0.70, y: h * 0.27)
        )

        // Right upper arm inner (armpit → inner arm)
        p.addCurve(
            to: CGPoint(x: w * 0.76, y: h * 0.30),
            control1: CGPoint(x: w * 0.73, y: h * 0.24),
            control2: CGPoint(x: w * 0.75, y: h * 0.27)
        )

        // Right inner elbow
        p.addCurve(
            to: CGPoint(x: w * 0.78, y: h * 0.35),
            control1: CGPoint(x: w * 0.765, y: h * 0.315),
            control2: CGPoint(x: w * 0.77, y: h * 0.335)
        )

        // Right forearm inner
        p.addCurve(
            to: CGPoint(x: w * 0.875, y: h * 0.455),
            control1: CGPoint(x: w * 0.82, y: h * 0.38),
            control2: CGPoint(x: w * 0.86, y: h * 0.42)
        )

        // Right hand
        p.addCurve(
            to: CGPoint(x: w * 0.90, y: h * 0.495),
            control1: CGPoint(x: w * 0.88, y: h * 0.47),
            control2: CGPoint(x: w * 0.915, y: h * 0.50)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.93, y: h * 0.49),
            control1: CGPoint(x: w * 0.915, y: h * 0.50),
            control2: CGPoint(x: w * 0.93, y: h * 0.50)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.90, y: h * 0.42),
            control1: CGPoint(x: w * 0.93, y: h * 0.48),
            control2: CGPoint(x: w * 0.91, y: h * 0.445)
        )

        // Right forearm outer — wider
        p.addCurve(
            to: CGPoint(x: w * 0.81, y: h * 0.34),
            control1: CGPoint(x: w * 0.88, y: h * 0.39),
            control2: CGPoint(x: w * 0.84, y: h * 0.36)
        )

        // Right elbow outer
        p.addCurve(
            to: CGPoint(x: w * 0.81, y: h * 0.28),
            control1: CGPoint(x: w * 0.81, y: h * 0.325),
            control2: CGPoint(x: w * 0.81, y: h * 0.30)
        )

        // Right upper arm outer — bicep bulge
        p.addCurve(
            to: CGPoint(x: w * 0.77, y: h * 0.21),
            control1: CGPoint(x: w * 0.81, y: h * 0.255),
            control2: CGPoint(x: w * 0.79, y: h * 0.23)
        )

        // Right deltoid cap
        p.addCurve(
            to: CGPoint(x: w * 0.73, y: h * 0.15),
            control1: CGPoint(x: w * 0.79, y: h * 0.18),
            control2: CGPoint(x: w * 0.77, y: h * 0.155)
        )

        // Right trap → neck
        p.addCurve(
            to: CGPoint(x: w * 0.54, y: h * 0.115),
            control1: CGPoint(x: w * 0.67, y: h * 0.13),
            control2: CGPoint(x: w * 0.62, y: h * 0.115)
        )

        p.closeSubpath()

        return p
    }
}

// MARK: - Back Body Shape

/// A muscular human body silhouette (back view) drawn with SwiftUI Path.
/// Visually distinct from front: wider lats / V-taper, visible shoulder blades
/// ridge, thicker trapezius, glute shape, hamstring mass.
struct BackBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // ── Head (slightly different — shows back of skull, bit flatter) ──
        p.addEllipse(in: CGRect(
            x: w * 0.435, y: h * 0.008,
            width: w * 0.13, height: h * 0.082
        ))

        // ── Neck (thicker, traps visible) ──
        p.move(to: CGPoint(x: w * 0.455, y: h * 0.085))
        p.addLine(to: CGPoint(x: w * 0.455, y: h * 0.115))
        p.addLine(to: CGPoint(x: w * 0.545, y: h * 0.115))
        p.addLine(to: CGPoint(x: w * 0.545, y: h * 0.085))
        p.closeSubpath()

        // ── Main body outline (back view) ──
        p.move(to: CGPoint(x: w * 0.455, y: h * 0.115))

        // Left trap → shoulder
        p.addCurve(
            to: CGPoint(x: w * 0.26, y: h * 0.15),
            control1: CGPoint(x: w * 0.37, y: h * 0.115),
            control2: CGPoint(x: w * 0.31, y: h * 0.13)
        )

        // Left rear deltoid
        p.addCurve(
            to: CGPoint(x: w * 0.22, y: h * 0.215),
            control1: CGPoint(x: w * 0.22, y: h * 0.155),
            control2: CGPoint(x: w * 0.20, y: h * 0.185)
        )

        // Left tricep outer
        p.addCurve(
            to: CGPoint(x: w * 0.185, y: h * 0.28),
            control1: CGPoint(x: w * 0.21, y: h * 0.23),
            control2: CGPoint(x: w * 0.185, y: h * 0.255)
        )

        // Tricep → elbow
        p.addCurve(
            to: CGPoint(x: w * 0.195, y: h * 0.34),
            control1: CGPoint(x: w * 0.185, y: h * 0.30),
            control2: CGPoint(x: w * 0.19, y: h * 0.325)
        )

        // Left forearm outer — wider
        p.addCurve(
            to: CGPoint(x: w * 0.10, y: h * 0.42),
            control1: CGPoint(x: w * 0.18, y: h * 0.36),
            control2: CGPoint(x: w * 0.12, y: h * 0.39)
        )

        // Left wrist
        p.addCurve(
            to: CGPoint(x: w * 0.09, y: h * 0.455),
            control1: CGPoint(x: w * 0.095, y: h * 0.435),
            control2: CGPoint(x: w * 0.09, y: h * 0.445)
        )

        // Left hand
        p.addCurve(
            to: CGPoint(x: w * 0.07, y: h * 0.49),
            control1: CGPoint(x: w * 0.08, y: h * 0.465),
            control2: CGPoint(x: w * 0.07, y: h * 0.48)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.10, y: h * 0.495),
            control1: CGPoint(x: w * 0.07, y: h * 0.50),
            control2: CGPoint(x: w * 0.085, y: h * 0.50)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.125, y: h * 0.455),
            control1: CGPoint(x: w * 0.115, y: h * 0.49),
            control2: CGPoint(x: w * 0.125, y: h * 0.47)
        )

        // Left forearm inner
        p.addCurve(
            to: CGPoint(x: w * 0.22, y: h * 0.35),
            control1: CGPoint(x: w * 0.14, y: h * 0.42),
            control2: CGPoint(x: w * 0.18, y: h * 0.38)
        )

        // Left inner elbow
        p.addCurve(
            to: CGPoint(x: w * 0.24, y: h * 0.30),
            control1: CGPoint(x: w * 0.23, y: h * 0.335),
            control2: CGPoint(x: w * 0.235, y: h * 0.315)
        )

        // Left tricep inner → armpit
        p.addCurve(
            to: CGPoint(x: w * 0.28, y: h * 0.22),
            control1: CGPoint(x: w * 0.25, y: h * 0.27),
            control2: CGPoint(x: w * 0.265, y: h * 0.24)
        )

        // Left lat — wider than front for V-taper
        p.addCurve(
            to: CGPoint(x: w * 0.30, y: h * 0.32),
            control1: CGPoint(x: w * 0.27, y: h * 0.25),
            control2: CGPoint(x: w * 0.28, y: h * 0.29)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.32, y: h * 0.38),
            control1: CGPoint(x: w * 0.31, y: h * 0.34),
            control2: CGPoint(x: w * 0.315, y: h * 0.36)
        )

        // Left waist indent
        p.addCurve(
            to: CGPoint(x: w * 0.35, y: h * 0.42),
            control1: CGPoint(x: w * 0.33, y: h * 0.395),
            control2: CGPoint(x: w * 0.34, y: h * 0.41)
        )

        // Left glute — round and prominent from back view
        p.addCurve(
            to: CGPoint(x: w * 0.28, y: h * 0.49),
            control1: CGPoint(x: w * 0.34, y: h * 0.44),
            control2: CGPoint(x: w * 0.29, y: h * 0.47)
        )

        // Left hamstring outer — WIDE muscular
        p.addCurve(
            to: CGPoint(x: w * 0.27, y: h * 0.57),
            control1: CGPoint(x: w * 0.265, y: h * 0.51),
            control2: CGPoint(x: w * 0.26, y: h * 0.54)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.29, y: h * 0.64),
            control1: CGPoint(x: w * 0.275, y: h * 0.59),
            control2: CGPoint(x: w * 0.28, y: h * 0.62)
        )

        // Left knee back
        p.addCurve(
            to: CGPoint(x: w * 0.31, y: h * 0.70),
            control1: CGPoint(x: w * 0.30, y: h * 0.66),
            control2: CGPoint(x: w * 0.305, y: h * 0.68)
        )

        // Left calf outer — big diamond shape from back
        p.addCurve(
            to: CGPoint(x: w * 0.295, y: h * 0.76),
            control1: CGPoint(x: w * 0.315, y: h * 0.72),
            control2: CGPoint(x: w * 0.31, y: h * 0.74)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.32, y: h * 0.87),
            control1: CGPoint(x: w * 0.29, y: h * 0.80),
            control2: CGPoint(x: w * 0.305, y: h * 0.845)
        )

        // Left ankle
        p.addLine(to: CGPoint(x: w * 0.325, y: h * 0.90))

        // Left heel / foot (narrower heel from back)
        p.addLine(to: CGPoint(x: w * 0.31, y: h * 0.935))
        p.addCurve(
            to: CGPoint(x: w * 0.31, y: h * 0.95),
            control1: CGPoint(x: w * 0.30, y: h * 0.94),
            control2: CGPoint(x: w * 0.30, y: h * 0.945)
        )
        p.addLine(to: CGPoint(x: w * 0.37, y: h * 0.95))
        p.addCurve(
            to: CGPoint(x: w * 0.375, y: h * 0.90),
            control1: CGPoint(x: w * 0.38, y: h * 0.945),
            control2: CGPoint(x: w * 0.38, y: h * 0.925)
        )

        // Left calf inner
        p.addCurve(
            to: CGPoint(x: w * 0.385, y: h * 0.77),
            control1: CGPoint(x: w * 0.375, y: h * 0.87),
            control2: CGPoint(x: w * 0.385, y: h * 0.82)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.39, y: h * 0.70),
            control1: CGPoint(x: w * 0.39, y: h * 0.74),
            control2: CGPoint(x: w * 0.395, y: h * 0.72)
        )

        // Left knee inner
        p.addCurve(
            to: CGPoint(x: w * 0.39, y: h * 0.65),
            control1: CGPoint(x: w * 0.385, y: h * 0.685),
            control2: CGPoint(x: w * 0.385, y: h * 0.665)
        )

        // Left inner thigh (hamstring)
        p.addCurve(
            to: CGPoint(x: w * 0.43, y: h * 0.52),
            control1: CGPoint(x: w * 0.40, y: h * 0.61),
            control2: CGPoint(x: w * 0.415, y: h * 0.56)
        )

        // ── Flat crotch (narrower) ──
        p.addLine(to: CGPoint(x: w * 0.45, y: h * 0.50))
        p.addLine(to: CGPoint(x: w * 0.55, y: h * 0.50))
        p.addLine(to: CGPoint(x: w * 0.57, y: h * 0.52))

        // ── Right side (mirror of left) ──

        // Right inner thigh
        p.addCurve(
            to: CGPoint(x: w * 0.61, y: h * 0.65),
            control1: CGPoint(x: w * 0.585, y: h * 0.56),
            control2: CGPoint(x: w * 0.60, y: h * 0.61)
        )

        // Right knee inner
        p.addCurve(
            to: CGPoint(x: w * 0.61, y: h * 0.70),
            control1: CGPoint(x: w * 0.615, y: h * 0.665),
            control2: CGPoint(x: w * 0.615, y: h * 0.685)
        )

        // Right calf inner
        p.addCurve(
            to: CGPoint(x: w * 0.615, y: h * 0.77),
            control1: CGPoint(x: w * 0.605, y: h * 0.72),
            control2: CGPoint(x: w * 0.61, y: h * 0.74)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.625, y: h * 0.90),
            control1: CGPoint(x: w * 0.615, y: h * 0.82),
            control2: CGPoint(x: w * 0.625, y: h * 0.87)
        )

        // Right foot / heel
        p.addLine(to: CGPoint(x: w * 0.63, y: h * 0.95))
        p.addLine(to: CGPoint(x: w * 0.69, y: h * 0.95))
        p.addCurve(
            to: CGPoint(x: w * 0.69, y: h * 0.935),
            control1: CGPoint(x: w * 0.70, y: h * 0.945),
            control2: CGPoint(x: w * 0.70, y: h * 0.94)
        )
        p.addLine(to: CGPoint(x: w * 0.675, y: h * 0.90))

        // Right ankle
        p.addLine(to: CGPoint(x: w * 0.68, y: h * 0.87))

        // Right calf outer
        p.addCurve(
            to: CGPoint(x: w * 0.705, y: h * 0.76),
            control1: CGPoint(x: w * 0.695, y: h * 0.845),
            control2: CGPoint(x: w * 0.71, y: h * 0.80)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.69, y: h * 0.70),
            control1: CGPoint(x: w * 0.69, y: h * 0.74),
            control2: CGPoint(x: w * 0.695, y: h * 0.72)
        )

        // Right knee
        p.addCurve(
            to: CGPoint(x: w * 0.71, y: h * 0.64),
            control1: CGPoint(x: w * 0.695, y: h * 0.68),
            control2: CGPoint(x: w * 0.70, y: h * 0.66)
        )

        // Right hamstring outer
        p.addCurve(
            to: CGPoint(x: w * 0.73, y: h * 0.57),
            control1: CGPoint(x: w * 0.72, y: h * 0.62),
            control2: CGPoint(x: w * 0.725, y: h * 0.59)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.72, y: h * 0.49),
            control1: CGPoint(x: w * 0.74, y: h * 0.54),
            control2: CGPoint(x: w * 0.735, y: h * 0.51)
        )

        // Right glute
        p.addCurve(
            to: CGPoint(x: w * 0.65, y: h * 0.42),
            control1: CGPoint(x: w * 0.71, y: h * 0.47),
            control2: CGPoint(x: w * 0.66, y: h * 0.44)
        )

        // Right waist
        p.addCurve(
            to: CGPoint(x: w * 0.68, y: h * 0.38),
            control1: CGPoint(x: w * 0.66, y: h * 0.41),
            control2: CGPoint(x: w * 0.67, y: h * 0.395)
        )

        // Right lat — wider than front for V-taper
        p.addCurve(
            to: CGPoint(x: w * 0.70, y: h * 0.32),
            control1: CGPoint(x: w * 0.685, y: h * 0.36),
            control2: CGPoint(x: w * 0.69, y: h * 0.34)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.72, y: h * 0.22),
            control1: CGPoint(x: w * 0.715, y: h * 0.29),
            control2: CGPoint(x: w * 0.73, y: h * 0.25)
        )

        // Right tricep inner → armpit
        p.addCurve(
            to: CGPoint(x: w * 0.76, y: h * 0.30),
            control1: CGPoint(x: w * 0.74, y: h * 0.24),
            control2: CGPoint(x: w * 0.75, y: h * 0.27)
        )

        // Right inner elbow
        p.addCurve(
            to: CGPoint(x: w * 0.78, y: h * 0.35),
            control1: CGPoint(x: w * 0.77, y: h * 0.315),
            control2: CGPoint(x: w * 0.77, y: h * 0.335)
        )

        // Right forearm inner — wider
        p.addCurve(
            to: CGPoint(x: w * 0.875, y: h * 0.455),
            control1: CGPoint(x: w * 0.82, y: h * 0.38),
            control2: CGPoint(x: w * 0.86, y: h * 0.42)
        )

        // Right hand
        p.addCurve(
            to: CGPoint(x: w * 0.90, y: h * 0.495),
            control1: CGPoint(x: w * 0.88, y: h * 0.47),
            control2: CGPoint(x: w * 0.915, y: h * 0.50)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.93, y: h * 0.49),
            control1: CGPoint(x: w * 0.915, y: h * 0.50),
            control2: CGPoint(x: w * 0.93, y: h * 0.50)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.90, y: h * 0.42),
            control1: CGPoint(x: w * 0.93, y: h * 0.48),
            control2: CGPoint(x: w * 0.91, y: h * 0.445)
        )

        // Right forearm outer — wider
        p.addCurve(
            to: CGPoint(x: w * 0.81, y: h * 0.34),
            control1: CGPoint(x: w * 0.88, y: h * 0.39),
            control2: CGPoint(x: w * 0.84, y: h * 0.36)
        )

        // Right elbow → tricep outer
        p.addCurve(
            to: CGPoint(x: w * 0.815, y: h * 0.28),
            control1: CGPoint(x: w * 0.81, y: h * 0.325),
            control2: CGPoint(x: w * 0.815, y: h * 0.30)
        )

        p.addCurve(
            to: CGPoint(x: w * 0.78, y: h * 0.215),
            control1: CGPoint(x: w * 0.815, y: h * 0.255),
            control2: CGPoint(x: w * 0.80, y: h * 0.23)
        )

        // Right rear deltoid
        p.addCurve(
            to: CGPoint(x: w * 0.74, y: h * 0.15),
            control1: CGPoint(x: w * 0.80, y: h * 0.185),
            control2: CGPoint(x: w * 0.78, y: h * 0.155)
        )

        // Right trap → neck
        p.addCurve(
            to: CGPoint(x: w * 0.545, y: h * 0.115),
            control1: CGPoint(x: w * 0.69, y: h * 0.13),
            control2: CGPoint(x: w * 0.63, y: h * 0.115)
        )

        p.closeSubpath()

        return p
    }
}

// MARK: - Front Body Detail Lines

/// Front muscle details: pec line, ab grid, quad teardrops.
struct FrontBodyDetails: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // Pec / chest line
        p.move(to: CGPoint(x: w * 0.34, y: h * 0.185))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.21),
            control: CGPoint(x: w * 0.42, y: h * 0.175)
        )
        p.addQuadCurve(
            to: CGPoint(x: w * 0.66, y: h * 0.185),
            control: CGPoint(x: w * 0.58, y: h * 0.175)
        )

        // Center ab line
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.22))
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.42))

        // Ab horizontal lines (softer, fewer)
        for yFrac in [0.27, 0.32, 0.37] {
            p.move(to: CGPoint(x: w * 0.44, y: h * yFrac))
            p.addLine(to: CGPoint(x: w * 0.56, y: h * yFrac))
        }

        // Left bicep line
        p.move(to: CGPoint(x: w * 0.23, y: h * 0.22))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.22, y: h * 0.30),
            control: CGPoint(x: w * 0.205, y: h * 0.26)
        )

        // Right bicep line
        p.move(to: CGPoint(x: w * 0.77, y: h * 0.22))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.78, y: h * 0.30),
            control: CGPoint(x: w * 0.795, y: h * 0.26)
        )

        // Left quad teardrop
        p.move(to: CGPoint(x: w * 0.35, y: h * 0.52))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.35, y: h * 0.63),
            control: CGPoint(x: w * 0.30, y: h * 0.575)
        )

        // Right quad teardrop
        p.move(to: CGPoint(x: w * 0.65, y: h * 0.52))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.65, y: h * 0.63),
            control: CGPoint(x: w * 0.70, y: h * 0.575)
        )

        return p
    }
}

// MARK: - Back Body Detail Lines

/// Back muscle details: spine, shoulder blades, lat lines, glute crease, hamstrings.
struct BackBodyDetails: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // Spine center line
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.115))
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.44))

        // Spine bumps
        for yFrac in stride(from: 0.13, through: 0.42, by: 0.03) {
            p.move(to: CGPoint(x: w * 0.495, y: h * yFrac))
            p.addLine(to: CGPoint(x: w * 0.505, y: h * (yFrac + 0.01)))
        }

        // Left scapula (triangular shape)
        p.move(to: CGPoint(x: w * 0.40, y: h * 0.17))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.36, y: h * 0.25),
            control: CGPoint(x: w * 0.33, y: h * 0.21)
        )
        p.addQuadCurve(
            to: CGPoint(x: w * 0.43, y: h * 0.27),
            control: CGPoint(x: w * 0.39, y: h * 0.27)
        )

        // Right scapula
        p.move(to: CGPoint(x: w * 0.60, y: h * 0.17))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.64, y: h * 0.25),
            control: CGPoint(x: w * 0.67, y: h * 0.21)
        )
        p.addQuadCurve(
            to: CGPoint(x: w * 0.57, y: h * 0.27),
            control: CGPoint(x: w * 0.61, y: h * 0.27)
        )

        // Lower back dimples
        p.addEllipse(in: CGRect(
            x: w * 0.43, y: h * 0.40,
            width: w * 0.025, height: h * 0.012
        ))
        p.addEllipse(in: CGRect(
            x: w * 0.545, y: h * 0.40,
            width: w * 0.025, height: h * 0.012
        ))

        // Glute crease / separation line
        p.move(to: CGPoint(x: w * 0.36, y: h * 0.485))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.49),
            control: CGPoint(x: w * 0.43, y: h * 0.478)
        )
        p.addQuadCurve(
            to: CGPoint(x: w * 0.64, y: h * 0.485),
            control: CGPoint(x: w * 0.57, y: h * 0.478)
        )

        // Left tricep horseshoe
        p.move(to: CGPoint(x: w * 0.22, y: h * 0.225))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.205, y: h * 0.30),
            control: CGPoint(x: w * 0.195, y: h * 0.26)
        )

        // Right tricep horseshoe
        p.move(to: CGPoint(x: w * 0.78, y: h * 0.225))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.795, y: h * 0.30),
            control: CGPoint(x: w * 0.805, y: h * 0.26)
        )

        // Left hamstring line
        p.move(to: CGPoint(x: w * 0.35, y: h * 0.53))
        p.addLine(to: CGPoint(x: w * 0.35, y: h * 0.63))

        // Right hamstring line
        p.move(to: CGPoint(x: w * 0.65, y: h * 0.53))
        p.addLine(to: CGPoint(x: w * 0.65, y: h * 0.63))

        return p
    }
}

// MARK: - Previews

#Preview("Front Body") {
    ZStack {
        FrontBodyShape()
            .fill(Color.gray.opacity(0.15))
        FrontBodyShape()
            .stroke(Color.gray.opacity(0.4), lineWidth: 1.5)
        FrontBodyDetails()
            .stroke(Color.gray.opacity(0.2), lineWidth: 0.8)
    }
    .frame(width: 260, height: 440)
    .padding()
}

#Preview("Back Body") {
    ZStack {
        BackBodyShape()
            .fill(Color.gray.opacity(0.15))
        BackBodyShape()
            .stroke(Color.gray.opacity(0.4), lineWidth: 1.5)
        BackBodyDetails()
            .stroke(Color.gray.opacity(0.2), lineWidth: 0.8)
    }
    .frame(width: 260, height: 440)
    .padding()
}
