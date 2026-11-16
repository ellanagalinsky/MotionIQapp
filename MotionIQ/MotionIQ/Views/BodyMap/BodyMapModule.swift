import SwiftUI

// MARK: - Body Map Module
//
// Self-contained module for body diagram interaction and injury management.
//
// Public API (used by other modules):
//   BodyMapView         — Full body map screen (tab entry point)
//   BodyDiagramView     — Reusable interactive body diagram component
//   BodySideToggle      — Front/back toggle component
//
// Dependencies (injected via environment or init):
//   AppState            — via @Environment, for loading user injuries
//   ExerciseRepository  — via BodyMapViewModel, for exercise data
//   InjuryFilter        — via BodyRegion.build(), for filtering
//   MIQ Theme           — colors, spacing, typography
//
// Internal (not used outside BodyMap/):
//   BodyRegionPaths     — Normalized path geometry for body regions
//   BodyRegionShape     — SwiftUI Shape wrapper for region paths
//   HumanBodyShape      — Silhouette shapes (Front/Back)
//   (injuries are added and changed in InjuryEntrySheet, Views/Onboarding/InjuriesStepView.swift)
//   InjurySelectorView  — 3D rotating injury selector (legacy)
//   RegionDetailPanel   — Detail panel showing region exercises and injuries

/// Namespace for body map module configuration.
enum BodyMapModule {
    /// Default view orientation for the body diagram.
    static let defaultShowFront = true
}
