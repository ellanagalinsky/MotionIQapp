# UI Architecture

## Design Philosophy

MotionIQ UI should feel:
- premium
- minimal
- calm
- coach-like

Inspired by:
- Apple Fitness
- WHOOP
- Levels

NOT:
- flashy
- cluttered
- over-designed

---

# Design Priorities

1. hierarchy
2. spacing
3. consistency
4. readability
5. subtle interactions

---

# Navigation

3-tab structure:

| Tab | Label | Icon | Root View |
|-----|-------|------|-----------|
| 0 | Home | `house.fill` | HomeView |
| 1 | Train | `bolt.fill` | BodySelectionView |
| 2 | You | `person.fill` | ProfileView |

Tab selection: `appState.selectedTab: AppTab`

Train flow:
```
BodySelectionView (body map + muscle selection)
  |
  v
GeneratedWorkoutView (workout preview)
  |
  v
ActiveWorkoutView (interactive session)
```

---

# Shared Components

| Component | File | Usage |
|-----------|------|-------|
| AppLayout | Components/AppLayout.swift | Page container |
| PrimaryButton | Components/PrimaryButton.swift | Full-width CTA with optional icon |
| MIQButton | Components/MIQButton.swift | Configurable button variants |
| MIQSectionHeader | Components/MIQSectionHeader.swift | Section title with optional action |
| MIQChip | Components/MIQChip.swift | Toggle chip for selections |
| MIQCard | Components/MIQCard.swift | Standard card container |
| MIQProgressBar | Components/MIQProgressBar.swift | Progress indicator |
| MIQEmptyState | Components/MIQEmptyState.swift | Empty state with icon + message |
| MIQLoadingView | Components/MIQLoadingView.swift | Loading spinner |
| GlassCardView | Components/GlassCardView.swift | Glassmorphism card |
| FloatingActionButton | Components/FloatingActionButton.swift | Floating circle button |
| ScaleButtonStyle | Theme/DesignSystem.swift | Press-to-scale button feedback |

---

# Visual Rules

## Spacing (MIQSpacing)

| Token | Value | Usage |
|-------|-------|-------|
| xs | 4 | Tight inline spacing |
| sm | 8 | Compact padding |
| md | 12 | Standard inter-element |
| lg | 16 | Card padding, section gaps |
| xl | 24 | Section spacing |
| xxl | 32 | Major section breaks |
| xxxl | 48 | Page-level spacing |
| buttonHeight | 48 | Standard button height |

## Corner Radius (DesignSystem.Radius)

| Token | Usage |
|-------|-------|
| small | Chips, badges, pills |
| medium | Buttons, inputs |
| card | Cards, panels |

## Animations (DesignSystem.Animation)

| Token | Usage |
|-------|-------|
| smooth | Standard transitions |
| quick | Toggle, checkbox feedback |

Rules:
- subtle only
- no flashy transitions
- staggered .opacity + .offset(y:) for list entries
- incremental .delay() per item (0.06-0.08s)

---

# Colors (DesignSystem.Colors)

| Token | Usage |
|-------|-------|
| background | Page background (dark) |
| card | Card/panel fill |
| surface | Input fields, secondary surfaces |
| accent | Primary CTA, links, active states (blue) |
| textPrimary | Headlines, primary content |
| textSecondary | Body text, descriptions |
| textTertiary | Captions, metadata, placeholders |
| border | Card borders (0.5pt) |
| separator | Dividers |
| success | Completed states, mild severity (green) |
| warning | Modified badge, moderate severity (amber) |
| error | Severe severity, destructive actions (red) |

## Severity Color Pattern

```swift
switch severity {
case .severe:   DesignSystem.Colors.error    // Red
case .moderate: DesignSystem.Colors.warning  // Amber
default:        DesignSystem.Colors.success  // Green
}
```

---

# Typography (DesignSystem.Typography)

| Token | Usage |
|-------|-------|
| largeTitle | Page titles |
| headline | Card titles, exercise names |
| subheadline | Subtitles, secondary info |
| callout | Greeting text, descriptions |
| caption | Metadata, tags |
| caption2 | Fine print, timestamps |
| metricSmall | Stat numbers |

---

# Card Pattern

All content cards follow this pattern:

```swift
.background(
    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
        .fill(DesignSystem.Colors.card)
)
.overlay(
    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
        .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
)
```

---

# State Management

`AppState` is `@Observable`, accessed via `@Environment(AppState.self)`.

NOT `ObservableObject`. NOT Combine.

Sheets require explicit `.environment(appState)`.
NavigationDestinations inherit environment automatically.

---

# Platform Guards

macOS compatibility requires `#if os(iOS)` for:
- `.navigationBarTitleDisplayMode(.inline)`
- `.toolbar(.hidden, for: .navigationBar)`
- `.toolbarBackground(.hidden, for: .navigationBar)`
- `.keyboardType(.decimalPad)` / `.keyboardType(.numberPad)`

---

# View Hierarchy

```
MotionIQApp
  |
  +-- OnboardingContainerView (if !hasCompletedOnboarding)
  |     +-- WelcomeStepView
  |     +-- NameStepView
  |     +-- GoalsStepView
  |     +-- ExperienceLevelStepView
  |     +-- EquipmentStepView
  |     +-- InjuryStepView
  |     +-- OnboardingCompleteView
  |
  +-- MainTabView (3 tabs)
        |
        +-- HomeView
        |     +-- ActiveProgramCard
        |     +-- QuickStatsCard
        |     +-- (sheet) ProgramBuilderView
        |
        +-- BodySelectionView
        |     +-- BodyMapView / BodyDiagramView
        |     +-- RegionDetailPanel
        |     +-- InjuryDetailSheet
        |     +-- (nav) GeneratedWorkoutView
        |           +-- (nav) ActiveWorkoutView
        |
        +-- ProfileView
              +-- UserInfoSection
              +-- EquipmentSection
              +-- InjuryListSection
              +-- SettingsSection
              +-- (sheet) EditProfileSheet
```

---

# Key Screens

## HomeView
- Time-aware greeting (morning/afternoon/evening)
- Bold 34pt user name
- "Start Training" accent CTA -> Train tab
- Quick action tiles (Program + Body Map)
- Active program card
- Injury status banner (severity-colored)
- Stats row (workouts, streak, programs)

## GeneratedWorkoutView
- Summary header (title adapts to goal, count, duration)
- Adaptation banner (if injuries, severity-colored)
- Exercise cards with staggered animation
- Each card: number, name, sets x reps pills, muscles, coaching reason, modified badge
- "Start Workout" button

## ActiveWorkoutView
- Live timer + progress ring
- Collapsible exercise cards
- Set count adjuster (+/- buttons)
- Per-set rows: weight (lb), reps, completion checkmark
- Bottom bar: End + Finish Workout
