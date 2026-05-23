import SwiftUI

/// Contains all path data for tappable body regions.
///
/// Coordinates are normalized (0–1) relative to the rendered image bounds.
/// The caller provides the actual image rect after scaledToFit layout, and
/// paths are scaled to match.
///
/// Front paths are calibrated to body_front.png (2000×2737, ratio ~0.73).
/// Back paths are calibrated to body_back.png (580×1000, ratio 0.58).
enum BodyRegionPaths {
    
    /// Returns the tappable path for a body part, scaled to the given image rect.
    ///
    /// - Parameters:
    ///   - part: The body region to draw.
    ///   - imageRect: The actual rendered image bounds (after scaledToFit).
    ///   - isFront: Whether the front view is showing.
    static func path(for part: BodyPart, in imageRect: CGRect, isFront: Bool) -> Path {
        let w = imageRect.width
        let h = imageRect.height
        let ox = imageRect.minX
        let oy = imageRect.minY
        
        /// Convert normalized coordinates to absolute points.
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: ox + nx * w, y: oy + ny * h)
        }
        
        /// Create a rounded rect from normalized coordinates.
        func nRect(_ nx: CGFloat, _ ny: CGFloat, _ nw: CGFloat, _ nh: CGFloat) -> CGRect {
            CGRect(x: ox + nx * w, y: oy + ny * h, width: nw * w, height: nh * h)
        }
        
        var path = Path()
        
        if isFront {
            frontPath(for: part, path: &path, pt: pt, nRect: nRect)
        } else {
            backPath(for: part, path: &path, pt: pt, nRect: nRect)
        }
        
        return path
    }
    
    // MARK: - Front Body Paths
    
    /// Front body regions calibrated to body_front.png anatomy.
    private static func frontPath(
        for part: BodyPart,
        path: inout Path,
        pt: (CGFloat, CGFloat) -> CGPoint,
        nRect: (CGFloat, CGFloat, CGFloat, CGFloat) -> CGRect
    ) {
        switch part {
            
        // MARK: Cervical Spine
        case .cervicalSpineLeft:
            path.addEllipse(in: nRect(0.39, 0.0, 0.11, 0.10))
            path.addRoundedRect(in: nRect(0.44, 0.09, 0.06, 0.04),
                                cornerSize: CGSize(width: 4, height: 4))

        case .cervicalSpineRight:
            path.addEllipse(in: nRect(0.50, 0.0, 0.11, 0.10))
            path.addRoundedRect(in: nRect(0.50, 0.09, 0.06, 0.04),
                                cornerSize: CGSize(width: 4, height: 4))

        // MARK: Shoulders
        case .shoulderLeft:
            path.move(to: pt(0.21, 0.13))
            path.addQuadCurve(to: pt(0.38, 0.13), control: pt(0.28, 0.10))
            path.addLine(to: pt(0.38, 0.19))
            path.addLine(to: pt(0.24, 0.19))
            path.closeSubpath()
            
        case .shoulderRight:
            path.move(to: pt(0.62, 0.13))
            path.addQuadCurve(to: pt(0.76, 0.13), control: pt(0.70, 0.10))
            path.addLine(to: pt(0.74, 0.19))
            path.addLine(to: pt(0.62, 0.19))
            path.closeSubpath()
            
        // MARK: Chest
        case .chest:
            path.move(to: pt(0.36, 0.13))
            path.addLine(to: pt(0.64, 0.13))
            path.addLine(to: pt(0.64, 0.24))
            path.addLine(to: pt(0.36, 0.24))
            path.closeSubpath()
            
        // MARK: Core / Abs
        case .coreAbs:
            path.move(to: pt(0.37, 0.24))
            path.addLine(to: pt(0.63, 0.24))
            path.addLine(to: pt(0.60, 0.40))
            path.addLine(to: pt(0.40, 0.40))
            path.closeSubpath()
            
        // Back-only parts — empty on front
        case .upperBack, .lowerBack:
            break
            
        // MARK: Upper Arms (Biceps front view)
        case .upperArmLeft:
            path.move(to: pt(0.16, 0.19))
            path.addLine(to: pt(0.26, 0.19))
            path.addLine(to: pt(0.23, 0.32))
            path.addLine(to: pt(0.14, 0.32))
            path.closeSubpath()
            
        case .upperArmRight:
            path.move(to: pt(0.74, 0.19))
            path.addLine(to: pt(0.84, 0.19))
            path.addLine(to: pt(0.86, 0.32))
            path.addLine(to: pt(0.77, 0.32))
            path.closeSubpath()
            
        // MARK: Elbows
        case .elbowLeft:
            path.addEllipse(in: nRect(0.13, 0.31, 0.11, 0.04))
            
        case .elbowRight:
            path.addEllipse(in: nRect(0.76, 0.31, 0.11, 0.04))
            
        // MARK: Forearms
        case .forearmLeft:
            path.move(to: pt(0.12, 0.35))
            path.addLine(to: pt(0.22, 0.35))
            path.addLine(to: pt(0.19, 0.47))
            path.addLine(to: pt(0.11, 0.47))
            path.closeSubpath()
            
        case .forearmRight:
            path.move(to: pt(0.78, 0.35))
            path.addLine(to: pt(0.88, 0.35))
            path.addLine(to: pt(0.89, 0.47))
            path.addLine(to: pt(0.81, 0.47))
            path.closeSubpath()
            
        // MARK: Wrists / Hands
        case .wristHandLeft:
            path.addRoundedRect(in: nRect(0.09, 0.47, 0.12, 0.06),
                                cornerSize: CGSize(width: 4, height: 4))
            
        case .wristHandRight:
            path.addRoundedRect(in: nRect(0.80, 0.47, 0.12, 0.06),
                                cornerSize: CGSize(width: 4, height: 4))
            
        // MARK: Hips (front = hip flexors / groin area)
        case .hipLeft:
            path.move(to: pt(0.34, 0.40))
            path.addLine(to: pt(0.48, 0.40))
            path.addLine(to: pt(0.45, 0.47))
            path.addLine(to: pt(0.32, 0.47))
            path.closeSubpath()
            
        case .hipRight:
            path.move(to: pt(0.52, 0.40))
            path.addLine(to: pt(0.66, 0.40))
            path.addLine(to: pt(0.68, 0.47))
            path.addLine(to: pt(0.55, 0.47))
            path.closeSubpath()
            
        // MARK: Upper Legs (Quads)
        case .upperLegLeft:
            path.move(to: pt(0.31, 0.47))
            path.addLine(to: pt(0.46, 0.47))
            path.addLine(to: pt(0.44, 0.65))
            path.addLine(to: pt(0.32, 0.65))
            path.closeSubpath()
            
        case .upperLegRight:
            path.move(to: pt(0.54, 0.47))
            path.addLine(to: pt(0.69, 0.47))
            path.addLine(to: pt(0.68, 0.65))
            path.addLine(to: pt(0.56, 0.65))
            path.closeSubpath()
            
        // MARK: Knees
        case .kneeLeft:
            path.addEllipse(in: nRect(0.32, 0.64, 0.12, 0.06))
            
        case .kneeRight:
            path.addEllipse(in: nRect(0.56, 0.64, 0.12, 0.06))
            
        // MARK: Lower Legs (Shins / Tibialis)
        case .lowerLegLeft:
            path.move(to: pt(0.33, 0.70))
            path.addLine(to: pt(0.44, 0.70))
            path.addLine(to: pt(0.43, 0.88))
            path.addLine(to: pt(0.34, 0.88))
            path.closeSubpath()
            
        case .lowerLegRight:
            path.move(to: pt(0.56, 0.70))
            path.addLine(to: pt(0.67, 0.70))
            path.addLine(to: pt(0.66, 0.88))
            path.addLine(to: pt(0.57, 0.88))
            path.closeSubpath()
            
        // MARK: Ankles / Feet
        case .ankleFootLeft:
            path.addRoundedRect(in: nRect(0.33, 0.88, 0.11, 0.08),
                                cornerSize: CGSize(width: 4, height: 4))
            
        case .ankleFootRight:
            path.addRoundedRect(in: nRect(0.56, 0.88, 0.11, 0.08),
                                cornerSize: CGSize(width: 4, height: 4))
        }
    }
    
    // MARK: - Back Body Paths
    
    /// Back body regions calibrated to body_back.png anatomy.
    private static func backPath(
        for part: BodyPart,
        path: inout Path,
        pt: (CGFloat, CGFloat) -> CGPoint,
        nRect: (CGFloat, CGFloat, CGFloat, CGFloat) -> CGRect
    ) {
        switch part {
            
        // MARK: Cervical Spine
        case .cervicalSpineLeft:
            path.addEllipse(in: nRect(0.38, 0.0, 0.12, 0.10))
            path.addRoundedRect(in: nRect(0.44, 0.09, 0.06, 0.04),
                                cornerSize: CGSize(width: 4, height: 4))

        case .cervicalSpineRight:
            path.addEllipse(in: nRect(0.50, 0.0, 0.12, 0.10))
            path.addRoundedRect(in: nRect(0.50, 0.09, 0.06, 0.04),
                                cornerSize: CGSize(width: 4, height: 4))

        // MARK: Shoulders
        case .shoulderLeft:
            path.move(to: pt(0.18, 0.13))
            path.addQuadCurve(to: pt(0.36, 0.13), control: pt(0.25, 0.10))
            path.addLine(to: pt(0.36, 0.20))
            path.addLine(to: pt(0.22, 0.20))
            path.closeSubpath()
            
        case .shoulderRight:
            path.move(to: pt(0.64, 0.13))
            path.addQuadCurve(to: pt(0.82, 0.13), control: pt(0.75, 0.10))
            path.addLine(to: pt(0.78, 0.20))
            path.addLine(to: pt(0.64, 0.20))
            path.closeSubpath()
            
        // Front-only parts — empty on back
        case .chest, .coreAbs:
            break
            
        // MARK: Upper Back (Traps, Rhomboids, Lats upper)
        case .upperBack:
            path.move(to: pt(0.33, 0.13))
            path.addLine(to: pt(0.67, 0.13))
            path.addLine(to: pt(0.66, 0.32))
            path.addLine(to: pt(0.34, 0.32))
            path.closeSubpath()
            
        // MARK: Lower Back (Erectors, Lats lower)
        case .lowerBack:
            path.move(to: pt(0.35, 0.32))
            path.addLine(to: pt(0.65, 0.32))
            path.addLine(to: pt(0.62, 0.44))
            path.addLine(to: pt(0.38, 0.44))
            path.closeSubpath()
            
        // MARK: Upper Arms (Triceps back view)
        case .upperArmLeft:
            path.move(to: pt(0.13, 0.20))
            path.addLine(to: pt(0.24, 0.20))
            path.addLine(to: pt(0.21, 0.34))
            path.addLine(to: pt(0.11, 0.34))
            path.closeSubpath()
            
        case .upperArmRight:
            path.move(to: pt(0.76, 0.20))
            path.addLine(to: pt(0.87, 0.20))
            path.addLine(to: pt(0.89, 0.34))
            path.addLine(to: pt(0.79, 0.34))
            path.closeSubpath()
            
        // MARK: Elbows
        case .elbowLeft:
            path.addEllipse(in: nRect(0.10, 0.33, 0.12, 0.04))
            
        case .elbowRight:
            path.addEllipse(in: nRect(0.78, 0.33, 0.12, 0.04))
            
        // MARK: Forearms
        case .forearmLeft:
            path.move(to: pt(0.09, 0.37))
            path.addLine(to: pt(0.20, 0.37))
            path.addLine(to: pt(0.17, 0.49))
            path.addLine(to: pt(0.08, 0.49))
            path.closeSubpath()
            
        case .forearmRight:
            path.move(to: pt(0.80, 0.37))
            path.addLine(to: pt(0.91, 0.37))
            path.addLine(to: pt(0.92, 0.49))
            path.addLine(to: pt(0.83, 0.49))
            path.closeSubpath()
            
        // MARK: Wrists / Hands
        case .wristHandLeft:
            path.addRoundedRect(in: nRect(0.06, 0.49, 0.12, 0.06),
                                cornerSize: CGSize(width: 4, height: 4))
            
        case .wristHandRight:
            path.addRoundedRect(in: nRect(0.82, 0.49, 0.12, 0.06),
                                cornerSize: CGSize(width: 4, height: 4))
            
        // MARK: Hips / Glutes
        case .hipLeft:
            path.move(to: pt(0.30, 0.40))
            path.addLine(to: pt(0.48, 0.40))
            path.addLine(to: pt(0.46, 0.50))
            path.addLine(to: pt(0.28, 0.50))
            path.closeSubpath()
            
        case .hipRight:
            path.move(to: pt(0.52, 0.40))
            path.addLine(to: pt(0.70, 0.40))
            path.addLine(to: pt(0.72, 0.50))
            path.addLine(to: pt(0.54, 0.50))
            path.closeSubpath()
            
        // MARK: Upper Legs (Hamstrings)
        case .upperLegLeft:
            path.move(to: pt(0.27, 0.50))
            path.addLine(to: pt(0.46, 0.50))
            path.addLine(to: pt(0.44, 0.67))
            path.addLine(to: pt(0.29, 0.67))
            path.closeSubpath()
            
        case .upperLegRight:
            path.move(to: pt(0.54, 0.50))
            path.addLine(to: pt(0.73, 0.50))
            path.addLine(to: pt(0.71, 0.67))
            path.addLine(to: pt(0.56, 0.67))
            path.closeSubpath()
            
        // MARK: Knees
        case .kneeLeft:
            path.addEllipse(in: nRect(0.29, 0.66, 0.14, 0.06))
            
        case .kneeRight:
            path.addEllipse(in: nRect(0.57, 0.66, 0.14, 0.06))
            
        // MARK: Lower Legs (Calves)
        case .lowerLegLeft:
            path.move(to: pt(0.30, 0.72))
            path.addLine(to: pt(0.43, 0.72))
            path.addLine(to: pt(0.41, 0.89))
            path.addLine(to: pt(0.32, 0.89))
            path.closeSubpath()
            
        case .lowerLegRight:
            path.move(to: pt(0.57, 0.72))
            path.addLine(to: pt(0.70, 0.72))
            path.addLine(to: pt(0.68, 0.89))
            path.addLine(to: pt(0.59, 0.89))
            path.closeSubpath()
            
        // MARK: Ankles / Feet
        case .ankleFootLeft:
            path.addRoundedRect(in: nRect(0.32, 0.89, 0.10, 0.07),
                                cornerSize: CGSize(width: 4, height: 4))
            
        case .ankleFootRight:
            path.addRoundedRect(in: nRect(0.59, 0.89, 0.10, 0.07),
                                cornerSize: CGSize(width: 4, height: 4))
        }
    }
}
