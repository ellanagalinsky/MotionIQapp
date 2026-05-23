# MotionIQ UI Prompts

> Prompts and guidelines for building and modifying the MotionIQ UI layer.
> Use these when asking an AI to create or edit views, components, or navigation.

---

## General UI Rules

When building UI for MotionIQ, follow these rules:

1. **Use DesignSystem tokens** -- never hardcode colors, fonts, spacing, or radii
2. **Dark theme only** -- `DesignSystem.Colors.background` is the page fill
3. **Card pattern** -- all content cards use `.fill(DesignSystem.Colors.card)` with `.stroke(DesignSystem.Colors.border, lineWidth: 0.5)`
4. **Platform guards** -- wrap iOS-only modifiers in `#if os(iOS)`:
   - `.navigationBarTitleDisplayMode`
   - `.toolbar(.hidden, for: .navigationBar)`
   - `.toolbarBackground(.hidden, for: .navigationBar)`
   - `.keyboardType()`
5. **No Combine** -- use Swift async/await instead
6. **@Observable pattern** -- AppState is `@Observable`, accessed via `@Environment(AppState.self)`
7. **ScaleButtonStyle** -- apply to custom button labels for press feedback
8. **Staggered animations** -- use `.opacity` + `.offset(y:)` with incremental `.delay()` for list entries

---

## Prompt: Create a New View

```
You are building a SwiftUI view for MotionIQ, a premium fitness app with a dark theme.

Design system:
- Colors: DesignSystem.Colors.background, .card, .surface, .accent, .textPrimary, .textSecondary, .textTertiary, .border, .separator, .success, .warning, .error
- Typography: DesignSystem.Typography.largeTitle, .headline, .subheadline, .callout, .caption, .caption2, .metricSmall
- Spacing: MIQSpacing.xs(4), .sm(8), .md(12), .lg(16), .xl(24), .xxl(32), .xxxl(48), .buttonHeight(48)
- Radius: DesignSystem.Radius.small, .medium, .card
- Animation: DesignSystem.Animation.smooth, .quick

State: Access AppState via @Environment(AppState.self)

Card pattern:
  .background(RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous).fill(DesignSystem.Colors.card))
  .overlay(RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous).stroke(DesignSystem.Colors.border, lineWidth: 0.5))

Button pattern:
  .buttonStyle(ScaleButtonStyle())

Platform: Wrap iOS-only modifiers in #if os(iOS). Never use Combine.

Create [DESCRIBE VIEW HERE].
```

---

## Prompt: Modify an Existing View

```
You are modifying a SwiftUI view in MotionIQ.

Rules:
- Only change what is requested. Do not refactor surrounding code.
- Use DesignSystem tokens for all colors, fonts, spacing, radii.
- Maintain existing animation patterns (staggered .opacity + .offset for lists).
- Keep #if os(iOS) guards for platform-specific modifiers.
- AppState is @Observable, accessed via @Environment(AppState.self).
- Do not add Combine imports or publishers.

File: [FILE PATH]
Change: [DESCRIBE CHANGE]
```

---

## Prompt: Build an Exercise Card Component

```
Build a SwiftUI exercise card for MotionIQ's workout display.

The card should show:
1. Exercise number (circle with DesignSystem.Colors.surface background)
2. Exercise name (DesignSystem.Typography.headline)
3. Sets x Reps as pills (subheadline value + caption2 label)
4. Primary muscles (caption2, tertiary color, dot-separated)
5. Coaching reason (brain.head.profile icon + caption text, accent color icon)
6. "Modified" badge if isSubstitution (capsule, warning color, 10pt semibold)
7. Modification reason if present (arrow.triangle.swap icon + caption2, warning color)

Data model:
  WorkoutItem(exercise: Exercise, sets: Int, reps: String, reason: String, isSubstitution: Bool, modificationReason: String?)

Use DesignSystem tokens. Card background with 0.5pt border overlay.
```

---

## Prompt: Build an Injury Status Banner

```
Build a SwiftUI injury status banner for MotionIQ.

Inputs:
- injuries: [Injury] (from appState.selectedInjuries)
- Each has: bodyPart.displayName, severity (.mild/.moderate/.severe)

Display:
- Colored dot (circle) sized 36x36 with severity-based fill:
  severe -> DesignSystem.Colors.error
  moderate -> DesignSystem.Colors.warning
  mild/default -> DesignSystem.Colors.success
- Title: "[count] Active Injur(y|ies)"
- Subtitle: first 2 injury names joined by ", " + overflow count
- Right side: "Workouts adapted" in severity accent color

Background: severity accent at 0.04 opacity
Border: severity accent at 0.12 opacity, 0.5pt
Corner radius: DesignSystem.Radius.card
```

---

## Prompt: Build an Interactive Set Row

```
Build a SwiftUI set row for MotionIQ's ActiveWorkoutView.

Inputs (Binding):
- setIndex: Int
- setLog: Binding<SetLog> where SetLog has: weight: Double, reps: Int, isCompleted: Bool

Layout (HStack):
1. Set number: caption, tertiary, 36pt width
2. Spacer
3. Weight: TextField "0" with .number format, 56pt width, surface background rounded rect
   + "lb" caption2 label. Wrap in 80pt frame.
4. Reps: TextField "0" with .number format, 40pt width, surface background. Wrap in 60pt frame.
5. Checkmark toggle: circle/checkmark.circle.fill, 22pt, success color when completed

#if os(iOS) guard on .keyboardType(.decimalPad) and .keyboardType(.numberPad)
Background: success at 0.03 opacity when completed, clear otherwise.
Padding: horizontal lg, vertical sm.
Toggle animation: DesignSystem.Animation.quick
```

---

## Prompt: Onboarding Step View

```
Build a SwiftUI onboarding step for MotionIQ.

Pattern for all steps:
- ZStack with DesignSystem.Colors.background ignoring safe area
- VStack with leading alignment
- Title: .largeTitle, textPrimary
- Subtitle: .callout, textSecondary
- Content area (selection chips, text fields, etc.)
- Spacer
- "Continue" PrimaryButton at bottom (disabled until valid selection)

Selection chips use MIQChip component.
Text fields use surface background with card corner radius.

OnboardingViewModel is accessed via @Bindable from parent.
Step data is written to viewModel properties, NOT directly to AppState.

Create a step for [DESCRIBE STEP].
```

---

## Component Reference

| Component | File | Usage |
|-----------|------|-------|
| PrimaryButton | Components/PrimaryButton.swift | Full-width CTA with optional icon |
| MIQButton | Components/MIQButton.swift | Configurable button variants |
| MIQChip | Components/MIQChip.swift | Toggle chip for selections |
| MIQCard | Components/MIQCard.swift | Standard card container |
| MIQProgressBar | Components/MIQProgressBar.swift | Progress indicator |
| MIQSectionHeader | Components/MIQSectionHeader.swift | Section title with optional action |
| MIQEmptyState | Components/MIQEmptyState.swift | Empty state with icon + message |
| MIQLoadingView | Components/MIQLoadingView.swift | Loading spinner |
| FloatingActionButton | Components/FloatingActionButton.swift | Floating circle button |
| GlassCardView | Components/GlassCardView.swift | Glassmorphism card |
| ScaleButtonStyle | Theme/DesignSystem.swift | Press-to-scale button style |

---

## Severity Color Pattern

Used across injury banners, badges, and status indicators:

```swift
func severityColor(for severity: Severity?) -> Color {
    switch severity {
    case .severe:   DesignSystem.Colors.error    // Red
    case .moderate: DesignSystem.Colors.warning  // Amber
    default:        DesignSystem.Colors.success  // Green
    }
}
```

---

## Navigation Patterns

### Tab switching (cross-tab navigation):
```swift
appState.selectedTab = .train
```

### Push navigation (within NavigationStack):
```swift
.navigationDestination(isPresented: $showNext) {
    NextView()
}
```

### Sheet presentation:
```swift
.sheet(isPresented: $showSheet) {
    SheetView()
        .environment(appState)
}
```

### Confirmation dialog:
```swift
.confirmationDialog("Title", isPresented: $showDialog) {
    Button("Action") { }
    Button("Cancel", role: .cancel) { }
} message: {
    Text("Detail message")
}
```
