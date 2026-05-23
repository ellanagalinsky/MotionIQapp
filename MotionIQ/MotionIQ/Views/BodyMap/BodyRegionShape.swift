import SwiftUI

/// A Shape wrapper for a specific body region, useful for clip shapes and hit testing.
struct BodyRegionShape: Shape {
    let bodyPart: BodyPart
    let isFront: Bool
    
    func path(in rect: CGRect) -> Path {
        BodyRegionPaths.path(for: bodyPart, in: rect, isFront: isFront)
    }
}
