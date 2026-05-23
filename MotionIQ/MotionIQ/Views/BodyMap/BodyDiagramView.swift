import SwiftUI

struct BodyDiagramView: View {
    let showFront: Bool
    let selectedPart: BodyPart?
    let injuredParts: [BodyPart: Severity]
    let onTapPart: (BodyPart) -> Void
    
    /// Aspect ratio of the front body image, used as the consistent
    /// container ratio for both views so they occupy the same space.
    private let containerAspectRatio: CGFloat = 2000.0 / 2737.0
    
    /// Native aspect ratio of the current source image.
    private var nativeImageAspectRatio: CGFloat {
        showFront ? 2000.0 / 2737.0 : 580.0 / 1000.0
    }
    
    var body: some View {
        GeometryReader { geometry in
            let containerSize = geometry.size
            let imageRect = fittedImageRect(in: containerSize)
            let parts = showFront ? BodyPart.frontParts : BodyPart.backParts
            
            ZStack {
                // Body image background — back image is scaled to match front image size
                Image(showFront ? "body_front" : "body_back")
                    .resizable()
                    .scaledToFit()
                    .frame(width: imageRect.width, height: imageRect.height)
                    .position(x: containerSize.width / 2, y: containerSize.height / 2)
                
                // Tappable regions, aligned to the rendered image bounds
                ForEach(parts) { part in
                    let regionPath = BodyRegionPaths.path(
                        for: part, in: imageRect, isFront: showFront
                    )
                    
                    regionPath
                        .fill(fillColor(for: part))
                        .overlay(
                            regionPath
                                .stroke(strokeColor(for: part), lineWidth: strokeWidth(for: part))
                        )
                        .contentShape(regionPath)
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                onTapPart(part)
                            }
                        }
                }
                
                // Selected region label
                if let selected = selectedPart,
                   parts.contains(selected) {
                    regionLabel(for: selected, in: imageRect)
                }
            }
        }
        .aspectRatio(containerAspectRatio, contentMode: .fit)
    }
    
    // MARK: - Image Rect Calculation
    
    /// Calculates the actual rect where the image renders within the container
    /// after `scaledToFit` is applied. This ensures overlay paths align exactly.
    /// Uses the native image aspect ratio so paths match the rendered image,
    /// while the container always uses the front image's aspect ratio.
    private func fittedImageRect(in containerSize: CGSize) -> CGRect {
        let containerAspect = containerSize.width / containerSize.height
        let imageAspect = nativeImageAspectRatio
        
        let imageWidth: CGFloat
        let imageHeight: CGFloat
        
        if imageAspect > containerAspect {
            // Image is wider than container — width-constrained
            imageWidth = containerSize.width
            imageHeight = containerSize.width / imageAspect
        } else {
            // Image is taller than container — height-constrained
            imageHeight = containerSize.height
            imageWidth = containerSize.height * imageAspect
        }
        
        let x = (containerSize.width - imageWidth) / 2
        let y = (containerSize.height - imageHeight) / 2
        
        return CGRect(x: x, y: y, width: imageWidth, height: imageHeight)
    }
    
    // MARK: - Region Label
    
    /// Floating label showing the region name and primary muscle group.
    private func regionLabel(for part: BodyPart, in imageRect: CGRect) -> some View {
        let regionPath = BodyRegionPaths.path(for: part, in: imageRect, isFront: showFront)
        let bounds = regionPath.boundingRect
        let centerX = bounds.midX
        let topY = max(bounds.minY - 28, imageRect.minY)
        
        return VStack(spacing: 2) {
            Text(part.displayName)
                .font(.caption.weight(.semibold))
            Text(part.primaryMuscleGroup.displayName)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .position(x: centerX, y: topY)
        .transition(.opacity.combined(with: .scale(scale: 0.8)))
    }
    
    // MARK: - Appearance
    
    private func fillColor(for part: BodyPart) -> Color {
        if let severity = injuredParts[part] {
            return severity.color.opacity(0.4)
        } else if selectedPart == part {
            return MIQColors.accentBlue.opacity(0.3)
        } else {
            return Color.clear
        }
    }
    
    private func strokeColor(for part: BodyPart) -> Color {
        if let severity = injuredParts[part] {
            return severity.color.opacity(0.8)
        } else if selectedPart == part {
            return MIQColors.accentBlue
        } else {
            return Color.clear
        }
    }
    
    private func strokeWidth(for part: BodyPart) -> CGFloat {
        if selectedPart == part || injuredParts[part] != nil {
            return 2
        }
        return 0
    }
}

#Preview("Front - Selected") {
    BodyDiagramView(
        showFront: true,
        selectedPart: .chest,
        injuredParts: [.kneeLeft: .mild, .shoulderRight: .moderate],
        onTapPart: { _ in }
    )
    .frame(height: 500)
    .padding()
}

#Preview("Back - Selected") {
    BodyDiagramView(
        showFront: false,
        selectedPart: .upperBack,
        injuredParts: [.lowerBack: .severe],
        onTapPart: { _ in }
    )
    .frame(height: 500)
    .padding()
}
