import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Standalone interactive body diagram for picking a body region.
/// No AppState required — calls `onSelect` with the tapped BodyPart and
/// optional side hint. Used in `AddInjurySheet` and anywhere a region
/// picker is needed without full injury-management state.
struct BodyRegionPickerView: View {
    let onSelect: (BodyPart, BodySide?) -> Void

    @State private var showFront = true
    @State private var tappedRegionID: UUID?

    var body: some View {
        VStack(spacing: MIQSpacing.md) {
            BodySideToggle(showFront: $showFront)
                .frame(width: 160)

            bodyDiagramContent
                .aspectRatio(2000.0 / 2737.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                        .stroke(Color.miqBorder, lineWidth: 0.5)
                )

            Text("Tap the region that's injured")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(DesignSystem.Colors.textTertiary)
        }
    }

    // MARK: - Body Diagram

    private var bodyDiagramContent: some View {
        GeometryReader { geometry in
            let containerSize = geometry.size
            let imageAspect: CGFloat = 2000.0 / 2737.0
            let containerAspect = containerSize.width / containerSize.height
            let imageWidth: CGFloat = imageAspect > containerAspect
                ? containerSize.width
                : containerSize.height * imageAspect
            let imageHeight: CGFloat = imageAspect > containerAspect
                ? containerSize.width / imageAspect
                : containerSize.height
            let imageRect = CGRect(
                x: (containerSize.width - imageWidth) / 2,
                y: (containerSize.height - imageHeight) / 2,
                width: imageWidth,
                height: imageHeight
            )
            let regions = showFront ? BodyRegionData.frontRegions : BodyRegionData.backRegions

            ZStack {
                // Body silhouette
                Image(showFront ? "body_front" : "body_back")
                    .resizable()
                    .scaledToFit()
                    .colorInvert()
                    .blendMode(.screen)
                    .frame(width: imageRect.width, height: imageRect.height)
                    .position(x: containerSize.width / 2, y: containerSize.height / 2)

                // Region overlays (highlight on tap feedback)
                ForEach(regions) { region in
                    let shape = polygonPath(for: region, in: imageRect)
                    let isTapped = tappedRegionID == region.id
                    shape
                        .fill(isTapped
                              ? DesignSystem.Colors.accent.opacity(0.35)
                              : Color.white.opacity(0.001))
                        .overlay(shape.stroke(
                            isTapped ? DesignSystem.Colors.accent.opacity(0.7) : Color.clear,
                            lineWidth: isTapped ? 1.5 : 0
                        ))
                        .scaleEffect(isTapped ? 1.04 : 1.0)
                        .animation(DesignSystem.Animation.quick, value: isTapped)
                        .allowsHitTesting(false)
                }

                // Transparent tap target
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        guard let region = smallestRegion(at: location, in: regions, imageRect: imageRect)
                        else { return }
                        #if canImport(UIKit)
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        #endif
                        tappedRegionID = region.id
                        withAnimation(DesignSystem.Animation.quick.delay(0.15)) {
                            tappedRegionID = nil
                        }
                        onSelect(region.bodyPart, region.bodySide)
                    }
            }
        }
    }

    // MARK: - Geometry helpers

    private let cornerFraction: CGFloat = 0.018

    private func polygonPath(for region: TappableBodyRegion, in imageRect: CGRect) -> Path {
        let pts = region.points.map { p in
            CGPoint(
                x: imageRect.origin.x + p.x * imageRect.width,
                y: imageRect.origin.y + p.y * imageRect.height
            )
        }
        guard pts.count >= 3 else { return Path() }
        let radius = min(imageRect.width, imageRect.height) * cornerFraction
        return Path { path in
            let count = pts.count
            for i in 0..<count {
                let prev = pts[(i - 1 + count) % count]
                let curr = pts[i]
                let next = pts[(i + 1) % count]
                let toPrev = CGPoint(x: prev.x - curr.x, y: prev.y - curr.y)
                let toNext = CGPoint(x: next.x - curr.x, y: next.y - curr.y)
                let lenPrev = hypot(toPrev.x, toPrev.y)
                let lenNext = hypot(toNext.x, toNext.y)
                let r = min(radius, lenPrev / 2, lenNext / 2)
                let startPt = CGPoint(x: curr.x + toPrev.x / lenPrev * r, y: curr.y + toPrev.y / lenPrev * r)
                let endPt   = CGPoint(x: curr.x + toNext.x / lenNext * r, y: curr.y + toNext.y / lenNext * r)
                if i == 0 { path.move(to: startPt) } else { path.addLine(to: startPt) }
                path.addQuadCurve(to: endPt, control: curr)
            }
            path.closeSubpath()
        }
    }

    private func smallestRegion(
        at point: CGPoint,
        in regions: [TappableBodyRegion],
        imageRect: CGRect
    ) -> TappableBodyRegion? {
        let norm = CGPoint(
            x: (point.x - imageRect.origin.x) / imageRect.width,
            y: (point.y - imageRect.origin.y) / imageRect.height
        )
        var hits: [(TappableBodyRegion, CGFloat)] = []
        for region in regions {
            if region.contains(norm) {
                let area = polygonArea(region.points)
                hits.append((region, area))
            }
        }
        return hits.min(by: { $0.1 < $1.1 })?.0
    }

    private func polygonArea(_ points: [CGPoint]) -> CGFloat {
        guard points.count >= 3 else { return 0 }
        var area: CGFloat = 0
        let n = points.count
        for i in 0..<n {
            let j = (i + 1) % n
            area += points[i].x * points[j].y
            area -= points[j].x * points[i].y
        }
        return abs(area) / 2
    }
}

#Preview {
    BodyRegionPickerView { part, side in
        print("Selected: \(part.displayName) \(side?.rawValue ?? "")")
    }
    .padding()
    .background(DesignSystem.Colors.background)
}
