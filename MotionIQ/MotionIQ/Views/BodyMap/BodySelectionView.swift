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
    @State private var showWorkout = false
    @State private var injurySheetRegion: TappableBodyRegion?

    private var hasSelection: Bool { !appState.selectedInjuries.isEmpty }
    private var canGenerate: Bool { hasSelection && !appState.filteredExercises.isEmpty }

    var body: some View {
        ZStack(alignment: .bottom) {
            AppLayout {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        // Header — medium emphasis
                        HStack(alignment: .firstTextBaseline) {
                            MIQSectionHeader(
                                title: "Body Map",
                                subtitle: headerSubtitle
                            )
                            Spacer()
                            BodySideToggle(showFront: $showFront)
                                .frame(width: 160)
                        }
                        .padding(.top, MIQSpacing.xxl)
                        .padding(.bottom, MIQSpacing.lg)

                        // Body diagram — highest emphasis, full-bleed visual center
                        bodyDiagramContent

                        // Subtle status line under diagram
                        if appState.isLoadingExercises {
                            HStack(spacing: 6) {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(DesignSystem.Colors.textTertiary)
                                Text("Loading exercises…")
                                    .font(DesignSystem.Typography.caption2)
                                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                            }
                            .padding(.top, 12)
                        } else if let error = appState.exerciseLoadError {
                            inlineErrorBanner(error)
                                .padding(.top, 12)
                        }

                        // Selected muscles — low emphasis, no card
                        if hasSelection {
                            selectedMusclesSummary
                                .padding(.top, 16)
                                .transition(.opacity)
                        }

                        // Reserve space for anchored button
                        Spacer().frame(height: canGenerate ? 100 : 32)
                    }
                }
            }

            // Button — anchored at bottom
            if canGenerate {
                VStack(spacing: 0) {
                    // Fade edge
                    LinearGradient(
                        colors: [DesignSystem.Colors.background.opacity(0), DesignSystem.Colors.background],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: 24)

                    PrimaryButton(title: "Generate Workout", icon: "bolt.fill") {
                        appState.generateWorkout()
                        showWorkout = true
                    }
                    .padding(.horizontal, MIQSpacing.lg)
                    .padding(.bottom, MIQSpacing.xl)
                    .background(DesignSystem.Colors.background)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(DesignSystem.Animation.smooth, value: appState.selectedInjuries)
        .navigationDestination(isPresented: $showWorkout) {
            GeneratedWorkoutView()
        }
        .sheet(item: $injurySheetRegion) { region in
            InjuryDetailSheet(
                bodyPart: region.bodyPart,
                existingInjury: appState.selectedInjuries.first { $0.bodyPart == region.bodyPart },
                onSave: { injury in
                    withAnimation(DesignSystem.Animation.smooth) {
                        saveInjuryFromSheet(injury, region: region)
                    }
                },
                onRemove: {
                    withAnimation(DesignSystem.Animation.smooth) {
                        removeInjuryAndDeselect(
                            appState.selectedInjuries.first { $0.bodyPart == region.bodyPart }
                            ?? Injury(name: region.name, bodyPart: region.bodyPart)
                        )
                    }
                }
            )
            .environment(appState)
        }
    }

    // MARK: - Header Subtitle

    private var headerSubtitle: String {
        if appState.isLoadingExercises {
            return "Loading exercises…"
        }
        if appState.selectedInjuries.isEmpty {
            return "Tap to mark injuries"
        }
        return "\(appState.selectedInjuries.count) injur\(appState.selectedInjuries.count == 1 ? "y" : "ies") selected"
    }

    // MARK: - Body Diagram Content

    private var bodyDiagramContent: some View {
        ZStack(alignment: .topTrailing) {
            GeometryReader { geometry in
                let containerSize = geometry.size
                let imageRect = fittedImageRect(in: containerSize)
                let regions = showFront
                    ? BodyRegionData.frontRegions
                    : BodyRegionData.backRegions

                ZStack {
                    Image(showFront ? "body_front" : "body_back")
                        .resizable()
                        .scaledToFit()
                        .colorInvert()
                        .colorMultiply(Color(red: 0.55, green: 0.58, blue: 0.62))
                        .blendMode(.screen)
                        .frame(width: imageRect.width, height: imageRect.height)
                        .position(x: containerSize.width / 2,
                                  y: containerSize.height / 2)

                    ForEach(regions) { region in
                        let shape = polygonPath(for: region, in: imageRect)
                        let selected = isRegionSelected(region)
                        let isTapped = tappedRegionID == region.id
                        let accent = DesignSystem.Colors.accent
                        let scale: CGFloat = isTapped ? 1.04 : 1.0

                        shape
                            .fill(selected ? accent.opacity(0.25) : Color.white.opacity(0.001))
                            .overlay(
                                shape.stroke(
                                    selected ? accent.opacity(0.6) : Color.clear,
                                    lineWidth: selected ? 1.5 : 0
                                )
                            )
                            .scaleEffect(scale)
                            .allowsHitTesting(false)
                    }
                    .animation(DesignSystem.Animation.smooth, value: appState.selectedInjuries)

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
                            withAnimation(DesignSystem.Animation.quick.delay(0.15)) {
                                tappedRegionID = nil
                            }
                            injurySheetRegion = region
                        }
                }
            }
            .aspectRatio(2000.0 / 2737.0, contentMode: .fit)

            if !appState.selectedInjuries.isEmpty {
                injurySideList
            }
        }
    }

    // MARK: - Injury Side List

    private var injurySideList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("INJURIES")
                .font(.system(size: 9, weight: .black))
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .tracking(1)
                .padding(.bottom, 2)

            ForEach(appState.selectedInjuries) { injury in
                HStack(spacing: 6) {
                    Circle()
                        .fill(DesignSystem.Colors.error)
                        .frame(width: 5, height: 5)

                    Text(injury.name)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Button {
                        withAnimation(DesignSystem.Animation.smooth) {
                            removeInjuryAndDeselect(injury)
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(DesignSystem.Colors.textTertiary)
                            .frame(width: 16, height: 16)
                            .background(Circle().fill(DesignSystem.Colors.surface))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
        .frame(width: 120)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Radius.small, style: .continuous)
                .fill(DesignSystem.Colors.card.opacity(0.6))
        )
        .padding(.top, 40)
    }

    // MARK: - Inline Error Banner

    private func inlineErrorBanner(_ error: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 11))
                .foregroundStyle(DesignSystem.Colors.warning)

            Text(error)
                .font(DesignSystem.Typography.caption2)
                .foregroundStyle(DesignSystem.Colors.textTertiary)
                .lineLimit(1)

            Spacer()

            Button {
                Task { await appState.loadExercises() }
            } label: {
                Text("Retry")
                    .font(DesignSystem.Typography.caption2)
                    .foregroundStyle(DesignSystem.Colors.accent)
            }
        }
    }

    // MARK: - Selected Summary

    private var selectedMusclesSummary: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(appState.selectedInjuries.count) injur\(appState.selectedInjuries.count == 1 ? "y" : "ies")")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(DesignSystem.Colors.textTertiary)

                Text("·")
                    .foregroundStyle(DesignSystem.Colors.textTertiary)

                Text("\(appState.filteredExercises.count) safe exercises")
                    .font(DesignSystem.Typography.caption)
                    .foregroundStyle(appState.filteredExercises.isEmpty
                                    ? DesignSystem.Colors.error
                                    : DesignSystem.Colors.accent)
            }

            FlowLayout(spacing: MIQSpacing.sm) {
                ForEach(appState.selectedInjuries) { injury in
                    HStack(spacing: 4) {
                        Text(injury.name)
                            .font(DesignSystem.Typography.caption)
                        Button {
                            withAnimation(DesignSystem.Animation.smooth) {
                                removeInjuryAndDeselect(injury)
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 8, weight: .bold))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, MIQSpacing.sm)
                    .padding(.vertical, MIQSpacing.xs)
                    .background(Capsule().fill(DesignSystem.Colors.error.opacity(0.12)))
                    .foregroundStyle(DesignSystem.Colors.error)
                }
            }
        }
    }

    // MARK: - Image Rect

    private let frontAspectRatio: CGFloat = 2000.0 / 2737.0
    private let backAspectRatio: CGFloat = 2000.0 / 2737.0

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

    private let cornerFraction: CGFloat = 0.018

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

                let toPrev = CGPoint(x: prev.x - curr.x, y: prev.y - curr.y)
                let toNext = CGPoint(x: next.x - curr.x, y: next.y - curr.y)

                let lenPrev = hypot(toPrev.x, toPrev.y)
                let lenNext = hypot(toNext.x, toNext.y)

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

    private func denormalize(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(
            x: rect.origin.x + point.x * rect.width,
            y: rect.origin.y + point.y * rect.height
        )
    }

    // MARK: - Overlap Resolution

    private func smallestRegion(
        at point: CGPoint,
        in regions: [TappableBodyRegion],
        imageRect: CGRect
    ) -> TappableBodyRegion? {
        let normalized = CGPoint(
            x: (point.x - imageRect.origin.x) / imageRect.width,
            y: (point.y - imageRect.origin.y) / imageRect.height
        )

        var hits: [(region: TappableBodyRegion, area: CGFloat)] = []
        for region in regions {
            if region.contains(normalized) {
                hits.append((region, polygonArea(region.points)))
            }
        }

        return hits.min(by: { $0.area < $1.area })?.region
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

    // MARK: - Selection

    private func isRegionSelected(_ region: TappableBodyRegion) -> Bool {
        appState.isRegionInjured(region)
    }

    private func saveInjuryFromSheet(_ injury: Injury, region: TappableBodyRegion) {
        if let idx = appState.selectedInjuries.firstIndex(where: { $0.bodyPart == injury.bodyPart }) {
            appState.selectedInjuries[idx] = injury
        } else {
            appState.selectedInjuries.append(injury)
        }

        let sel = MuscleSelection(muscle: region.muscle, side: region.bodySide)
        if !appState.selectedMuscleSelections.contains(sel) {
            appState.selectedMuscleSelections.append(sel)
        }

        appState.currentUser?.injuries = appState.selectedInjuries
    }

    private func removeInjuryAndDeselect(_ injury: Injury) {
        let matchingRegions = (BodyRegionData.frontRegions + BodyRegionData.backRegions)
            .filter { $0.name == injury.name }
        for region in matchingRegions {
            let sel = MuscleSelection(muscle: region.muscle, side: region.bodySide)
            appState.selectedMuscleSelections.removeAll { $0 == sel }
        }
        appState.removeInjury(injury)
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
