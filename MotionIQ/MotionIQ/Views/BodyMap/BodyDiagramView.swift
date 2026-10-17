import SwiftUI

struct BodyDiagramView: View {
    let showFront: Bool
    let selectedPart: BodyPart?
    let injuredParts: [BodyPart: Severity]
    let onTapPart: (BodyPart) -> Void

    /// Location of the user's most recent tap (in GeometryReader coords).
    /// Used to render a circle marker at the exact tap point.
    @State private var tapPoint: CGPoint?

    /// Aspect ratio of the front body image, used as the consistent
    /// container ratio for both views so they occupy the same space.
    private let containerAspectRatio: CGFloat = 2000.0 / 2737.0
    
    /// Native aspect ratio of the current source image.
    private var nativeImageAspectRatio: CGFloat {
        showFront ? 2000.0 / 2737.0 : 580.0 / 1000.0
    }
    
    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let imageRect = fittedImageRect(in: size)
            let parts = showFront ? BodyPart.frontParts : BodyPart.backParts

            ZStack(alignment: .topLeading) {
                // Anchor the ZStack to the full geometry
                Color.clear
                    .frame(width: size.width, height: size.height)

                // Body image — inverted so the dark silhouette becomes white,
                // then screen blend removes the black background so it floats
                // cleanly against the dark app background.
                Image(showFront ? "body_front" : "body_back")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .colorInvert()
                    .blendMode(.screen)
                    .frame(width: imageRect.width, height: imageRect.height)
                    .offset(x: imageRect.minX, y: imageRect.minY)

                // Tap-anywhere overlay — covers the full image area.
                // .onTapGesture(coordinateSpace:) is the standard, reliable
                // API for capturing the tap location relative to a view.
                Color.white.opacity(0.001)
                    .frame(width: imageRect.width, height: imageRect.height)
                    .contentShape(Rectangle())
                    .onTapGesture(coordinateSpace: .local) { location in
                        // Convert local tap (inside the overlay) to ZStack coords
                        let zstackPoint = CGPoint(
                            x: location.x + imageRect.minX,
                            y: location.y + imageRect.minY
                        )
                        handleTap(at: zstackPoint, in: imageRect, parts: parts)
                    }
                    .offset(x: imageRect.minX, y: imageRect.minY)

                // Persistent injury markers — one per injured body part,
                // anchored to the region center and colored by severity.
                // Only drawn for parts visible on the current view (front/back).
                ForEach(parts.filter { injuredParts[$0] != nil }, id: \.self) { part in
                    if let severity = injuredParts[part] {
                        let bounds = BodyRegionPaths.path(for: part, in: imageRect, isFront: showFront).boundingRect
                        if !bounds.isEmpty {
                            injuryMarker(severity: severity)
                                .offset(x: bounds.midX - 24, y: bounds.midY - 24)
                                .allowsHitTesting(false)
                        }
                    }
                }

                // Transient tap marker — drawn at the most recent tap point
                // to give immediate visual feedback while picking a region.
                // Once saved as an injury, the persistent marker (above) takes over.
                if let pt = tapPoint, selectedPart.flatMap({ injuredParts[$0] }) == nil {
                    ZStack {
                        Circle().fill(MIQColors.accentBlue.opacity(0.55))
                        Circle().strokeBorder(.white, lineWidth: 3)
                    }
                    .frame(width: 56, height: 56)
                    .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 2)
                    .offset(x: pt.x - 28, y: pt.y - 28)
                    .allowsHitTesting(false)
                }

                if let selected = selectedPart, parts.contains(selected) {
                    regionLabel(for: selected, in: imageRect)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .aspectRatio(containerAspectRatio, contentMode: .fit)
    }

    // MARK: - Tap Handling

    /// Hit-tests a tap location against all body-region polygons and
    /// updates the selection. ALWAYS places the marker at the tap point
    /// even if no region is hit, so the user gets visual feedback that
    /// their tap registered.
    private func handleTap(at location: CGPoint, in imageRect: CGRect, parts: [BodyPart]) {
        print("[BodyDiagram] tap @ \(location), imageRect=\(imageRect)")

        // Always show the marker at the tap point — visual feedback first.
        withAnimation(.easeInOut(duration: 0.2)) {
            tapPoint = location
        }

        // Then try to resolve which body part was hit.
        var hitPart: BodyPart?
        for part in parts {
            let path = BodyRegionPaths.path(for: part, in: imageRect, isFront: showFront)
            if path.contains(location) {
                hitPart = part
                break
            }
        }

        // Fallback: nearest region center within a reasonable radius
        if hitPart == nil {
            var bestDistance = CGFloat.infinity
            for part in parts {
                let bounds = BodyRegionPaths.path(for: part, in: imageRect, isFront: showFront).boundingRect
                guard !bounds.isEmpty else { continue }
                let dx = location.x - bounds.midX
                let dy = location.y - bounds.midY
                let distance = (dx * dx + dy * dy).squareRoot()
                if distance < bestDistance && distance < 100 {
                    bestDistance = distance
                    hitPart = part
                }
            }
        }

        if let part = hitPart {
            print("[BodyDiagram] resolved part: \(part.displayName)")
            withAnimation(.easeInOut(duration: 0.2)) {
                onTapPart(part)
            }
        } else {
            print("[BodyDiagram] no part resolved")
        }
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
    
    // MARK: - Injury Marker

    /// Persistent severity-colored circle marker that pins to an injury.
    /// Rendered inside a 48pt frame; positioned by the caller.
    private func injuryMarker(severity: Severity) -> some View {
        ZStack {
            Circle()
                .fill(severity.color.opacity(0.55))
            Circle()
                .strokeBorder(severity.color, lineWidth: 3)
            Image(systemName: severity.icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.4), radius: 1, x: 0, y: 1)
        }
        .frame(width: 48, height: 48)
        .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 2)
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
            return severity.color.opacity(0.55)
        } else if selectedPart == part {
            return MIQColors.accentBlue.opacity(0.5)
        } else {
            return MIQColors.accentBlue.opacity(0.30)
        }
    }

    private func strokeColor(for part: BodyPart) -> Color {
        if let severity = injuredParts[part] {
            return severity.color
        } else if selectedPart == part {
            return .white
        } else {
            return .white.opacity(0.9)
        }
    }

    private func strokeWidth(for part: BodyPart) -> CGFloat {
        if selectedPart == part || injuredParts[part] != nil {
            return 3
        }
        return 2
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
