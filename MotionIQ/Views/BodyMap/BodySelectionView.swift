import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Interactive body diagram that lets users tap polygon regions to
/// toggle muscle group selection. Uses `BodyRegionData` for region
/// definitions and writes selections into `AppState.selectedMuscles`.
struct BodySelectionView: View {
    @Environment(AppState.self) private var appState
    @State private var showFront = true
    @State private var tappedRegionID: UUID?
    @State private var scrollOffset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            AppLayout {
                ScrollView {
                    VStack(spacing: DesignSystem.Spacing.large) {
                        // Header with parallax
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
                            Text("Train Smart")
                                .font(DesignSystem.Typography.title)
                                .offset(y: scrollOffset * 0.3)

                            Text("Select areas to train")
                                .font(DesignSystem.Typography.subtitle)
                                .foregroundColor(.gray)
                                .offset(y: scrollOffset * 0.15)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        // Front / Back toggle
                        BodySideToggle(showFront: $showFront)

                        // Body diagram wrapped in glass card
                        GlassCardView {
                            GeometryReader { geometry in
                                let containerSize = geometry.size
                                let imageRect = fittedImageRect(in: containerSize)
                                let regions = showFront
                                    ? BodyRegionData.frontRegions
                                    : BodyRegionData.backRegions

                                ZStack {
                                    // Body image
                                    Image(showFront ? "body_front" : "body_back")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: imageRect.width, height: imageRect.height)
                                        .position(x: containerSize.width / 2,
                                                  y: containerSize.height / 2)

                                    // Polygon overlays (visual only — tap handled below)
                                    ForEach(regions) { region in
                                        let shape = polygonPath(for: region, in: imageRect)
                                        let selected = isRegionSelected(region)
                                        let isTapped = tappedRegionID == region.id

                                        let accent = accentColor(for: region.bodySide)
                                        let scale: CGFloat = isTapped ? 1.06 : (selected ? 1.02 : 1.0)

                                        shape
                                            .fill(selected ? accent.opacity(0.30) : Color.white.opacity(0.001))
                                            .overlay(
                                                shape.stroke(
                                                    selected ? accent.opacity(0.85) : Color.clear,
                                                    lineWidth: selected ? 2.5 : 0
                                                )
                                            )
                                            .shadow(
                                                color: selected ? accent.opacity(0.35) : .clear,
                                                radius: selected ? 8 : 0
                                            )
                                            .scaleEffect(scale)
                                            .allowsHitTesting(false)
                                    }
                                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: appState.selectedMuscleSelections)

                                    // Single tap handler that resolves overlaps by
                                    // picking the smallest region containing the tap.
                                    Color.clear
                                        .contentShape(Rectangle())
                                        .onTapGesture { location in
                                            guard let region = smallestRegion(
                                                at: location, in: regions, imageRect: imageRect
                                            ) else { return }

                                            #if canImport(UIKit)
                                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                            #endif
                                            tappedRegionID = region.id
                                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                                toggleRegion(region)
                                            }
                                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8).delay(0.15)) {
                                                tappedRegionID = nil
                                            }
                                        }
                                }
                            }
                            .aspectRatio(2000.0 / 2737.0, contentMode: .fit)
                        }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))

                        // Selected muscles summary
                        if !appState.selectedMuscleSelections.isEmpty {
                            selectedMusclesSummary
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }
                    .padding(.vertical, DesignSystem.Spacing.medium)
                    .background(
                        GeometryReader { geo in
                            Color.clear.preference(
                                key: ScrollOffsetKey.self,
                                value: geo.frame(in: .named("scroll")).minY
                            )
                        }
                    )
                }
                .coordinateSpace(name: "scroll")
                .onPreferenceChange(ScrollOffsetKey.self) { value in
                    scrollOffset = value
                }
            }

            if !appState.selectedMuscleSelections.isEmpty {
                FloatingActionButton {
                    appState.generateWorkout()
                }
                .padding(.trailing, 24)
                .padding(.bottom, 32)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: appState.selectedMuscleSelections)
    }

    // MARK: - Image Rect

    /// Matches the front-image aspect ratio so overlays align.
    private let frontAspectRatio: CGFloat = 2000.0 / 2737.0
    private let backAspectRatio: CGFloat = 580.0 / 1000.0

    private func fittedImageRect(in containerSize: CGSize) -> CGRect {
        let imageAspect = showFront ? frontAspectRatio : backAspectRatio
        let containerAspect = containerSize.width / containerSize.height

        let imageWidth: CGFloat
        let imageHeight: CGFloat

        if imageAspect > containerAspect {
            imageWidth = containerSize.width
            imageHeight = containerSize.width / imageAspect
        } else {
            imageHeight = containerSize.height
            imageWidth = containerSize.height * imageAspect
        }

        let x = (containerSize.width - imageWidth) / 2
        let y = (containerSize.height - imageHeight) / 2

        return CGRect(x: x, y: y, width: imageWidth, height: imageHeight)
    }

    // MARK: - Polygon Path

    /// Corner rounding radius as a fraction of the shorter image dimension.
    private let cornerFraction: CGFloat = 0.018

    /// Converts a region's normalized points into a `Path` with rounded
    /// corners. Uses simple arc-based rounding at each vertex — no heavy
    /// bezier math — keeping rendering fast.
    private func polygonPath(for region: TappableBodyRegion, in imageRect: CGRect) -> Path {
        let pts = region.points.map { denormalize($0, in: imageRect) }
        guard pts.count >= 3 else { return Path() }

        let radius = min(imageRect.width, imageRect.height) * cornerFraction

        return Path { path in
            let count = pts.count
            for i in 0..<count {
                let prev = pts[(i - 1 + count) % count]
                let curr = pts[i]
                let next = pts[(i + 1) % count]

                // Vectors from current vertex toward neighbors
                let toPrev = CGPoint(x: prev.x - curr.x, y: prev.y - curr.y)
                let toNext = CGPoint(x: next.x - curr.x, y: next.y - curr.y)

                let lenPrev = hypot(toPrev.x, toPrev.y)
                let lenNext = hypot(toNext.x, toNext.y)

                // Clamp radius so it doesn't exceed half the edge length
                let r = min(radius, lenPrev / 2, lenNext / 2)

                let startPt = CGPoint(
                    x: curr.x + toPrev.x / lenPrev * r,
                    y: curr.y + toPrev.y / lenPrev * r
                )
                let endPt = CGPoint(
                    x: curr.x + toNext.x / lenNext * r,
                    y: curr.y + toNext.y / lenNext * r
                )

                if i == 0 {
                    path.move(to: startPt)
                } else {
                    path.addLine(to: startPt)
                }
                path.addQuadCurve(to: endPt, control: curr)
            }
            path.closeSubpath()
        }
    }

    /// Maps a normalized (0–1) point to actual coordinates within the image rect.
    private func denormalize(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(
            x: rect.origin.x + point.x * rect.width,
            y: rect.origin.y + point.y * rect.height
        )
    }

    // MARK: - Overlap Resolution

    /// Finds the smallest region (by polygon area) that contains the tap point.
    /// Smaller regions are more specific, so they win when overlapping larger ones.
    private func smallestRegion(
        at point: CGPoint,
        in regions: [TappableBodyRegion],
        imageRect: CGRect
    ) -> TappableBodyRegion? {
        // Normalize the tap point back to 0–1 space for the hit test
        let normalized = CGPoint(
            x: (point.x - imageRect.origin.x) / imageRect.width,
            y: (point.y - imageRect.origin.y) / imageRect.height
        )

        // Collect all regions that contain the tap, paired with their area
        var hits: [(region: TappableBodyRegion, area: CGFloat)] = []
        for region in regions {
            if region.contains(normalized) {
                hits.append((region, polygonArea(region.points)))
            }
        }

        // Return the smallest by area
        return hits.min(by: { $0.area < $1.area })?.region
    }

    /// Shoelace formula for polygon area from normalized points.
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

    // MARK: - Selection

    /// Returns true if this specific region (muscle + bodySide) is selected.
    private func isRegionSelected(_ region: TappableBodyRegion) -> Bool {
        let sel = MuscleSelection(muscle: region.muscle, side: region.bodySide)
        return appState.selectedMuscleSelections.contains(sel)
    }

    /// Toggles the selection for a region's muscle + bodySide pair.
    private func toggleRegion(_ region: TappableBodyRegion) {
        let sel = MuscleSelection(muscle: region.muscle, side: region.bodySide)
        if let index = appState.selectedMuscleSelections.firstIndex(of: sel) {
            appState.selectedMuscleSelections.remove(at: index)
        } else {
            appState.selectedMuscleSelections.append(sel)
        }
    }

    // MARK: - Side Colors

    /// Accent color based on body side — subtle differentiation between left/right.
    private func accentColor(for side: BodySide) -> Color {
        switch side {
        case .left:  Color.blue
        case .right: Color.green
        case .both:  Color.indigo
        }
    }

    // MARK: - Summary

    private var selectedMusclesSummary: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.small) {
            Text("Selected Muscles")
                .font(DesignSystem.Typography.caption)
                .foregroundStyle(MIQColors.secondaryText)

            FlowLayout(spacing: DesignSystem.Spacing.small) {
                ForEach(appState.selectedMuscleSelections) { selection in
                    let accent = accentColor(for: selection.side)
                    Text(selection.displayName)
                        .font(DesignSystem.Typography.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(accent.opacity(0.12))
                        .foregroundStyle(accent)
                        .clipShape(Capsule())
                }
            }
        }
    }
}

// MARK: - Scroll Offset Preference Key

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

#Preview("Front") {
    BodySelectionView()
        .environment(AppState())
}

#Preview("Back") {
    BodySelectionView()
        .environment(AppState())
}
