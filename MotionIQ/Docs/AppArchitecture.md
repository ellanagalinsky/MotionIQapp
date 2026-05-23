# MotionIQ App Architecture

## Stack

Frontend:
- SwiftUI
- MVVM

Backend:
- Supabase

Architecture:
- modular services
- centralized AppState
- DesignSystem-driven UI

---

# Core Flow

```
Supabase
  |
  v
DTO Mapping (SupabaseExercise, SupabaseContraindication, SupabaseInjury, SupabaseModification)
  |
  v
Exercise Models (Exercise, ContraindicationRow, ExerciseModification)
  |
  v
Filtering Engine (ExerciseFilterService)
  |
  v
Substitution Engine (ModificationService)
  |
  v
Workout Generator (WorkoutGenerator)
  |
  v
UI Presentation (GeneratedWorkoutView -> ActiveWorkoutView)
```

---

# Major Systems

## AppState
Global state manager (`@Observable`, single source of truth):
- `allExercises: [Exercise]` -- 1,000 exercises from Supabase
- `contraindicationsByExercise: [String: [ContraindicationRow]]` -- 6,188 rows grouped by exercise UUID
- `exerciseModifications: [ExerciseModification]` -- 500 modification rules
- `filteredExercises: [Exercise]` -- auto-updated on selection change
- `generatedWorkout: [WorkoutItem]` -- output of workout generation
- `selectedMuscleSelections: [MuscleSelection]` -- body map selections
- `selectedInjuries: [Injury]` -- synced from user profile
- `activeTrainingGoal: TrainingGoal` -- drives prescription style
- `programs: [Program]` -- user's saved programs

Key behaviors:
- `didSet` on selections triggers `updateFilteredExercises()` automatically
- `loadExercises()` fetches all 3 tables concurrently on app launch
- Falls back to bundled JSON if Supabase fails
- User persisted to UserDefaults (JSON-encoded)

---

## ExerciseFilterService
Responsible for:
- muscle-group filtering (keep exercises matching selected muscles)
- injury-aware filtering (severity-gated contraindication removal)
- pre-filter prioritization (InjuryTolerance bias scoring)
- continuous safety scoring (+2 stable, -3 mild CI, -2 high joint load)
- substitution orchestration (delegates to ModificationService)

Pipeline stages:
1. Pre-filter scoring (bias pool toward safer movements)
2. Muscle filter (keep matching + rehab/prehab/mobility)
3. Contraindication filter (severity >= 2 removes, == 1 penalizes)
4. Substitution merge (safer alternatives for removed exercises)
5. Safety scoring (multi-factor ranking)
6. Sort by score descending

---

## ModificationService
Responsible for:
- finding substitutions for contraindicated exercises
- validating candidates are safe (not themselves contraindicated)
- ranking alternatives (lowest joint load -> lowest stability -> alphabetical)
- returning Substitution metadata for UI display

Data source: `modifications` table (500 rows) with load_change and stability_change fields.

---

## WorkoutGenerator
Responsible for:
- balanced programming (push/pull guarantee, pattern diversity)
- movement distribution (max 2 per pattern, max 3 compounds)
- goal-specific prescription (strength/hypertrophy/conditioning/rehab)
- rehab-specific tiered selection (isometric -> eccentric -> mobility -> light strength)
- coaching reason generation (substitution > injury > balance > fatigue > goal)
- load spreading (no back-to-back high joint-load exercises)

---

## DesignSystem
Responsible for:
- typography (largeTitle, headline, subheadline, callout, caption, caption2, metricSmall)
- colors (background, card, surface, accent, textPrimary/Secondary/Tertiary, border, separator, success, warning, error)
- spacing (xs=4, sm=8, md=12, lg=16, xl=24, xxl=32, xxxl=48, buttonHeight=48)
- radius (small, medium, card)
- animation (smooth, quick)
- interaction consistency (ScaleButtonStyle, card pattern, severity color mapping)

---

# Navigation

3-tab structure (NTC-inspired):

| Tab | Label | Icon | Root View |
|-----|-------|------|-----------|
| 0 | Home | `house.fill` | HomeView |
| 1 | Train | `bolt.fill` | BodySelectionView |
| 2 | You | `person.fill` | ProfileView |

Train flow: Body Map -> Muscle Selection -> Generate -> GeneratedWorkoutView -> ActiveWorkoutView

---

# Database

4 tables in Supabase (PostgREST):

| Table | Rows | PK Format | Role |
|-------|------|-----------|------|
| `exercises` | 1,000 | "EX0001" | Exercise catalog with biomechanical scores |
| `contraindications` | 6,188 | "CI00001" | Exercise-injury safety mappings |
| `Injuries` (capital I) | 255 | "INJ001" | Clinical injury profiles |
| `modifications` | 500 | "MOD0001" | Safer exercise alternatives |

All string IDs converted to deterministic UUIDs via `stableUUID(from:)`.
All columns NOT NULL. Decoded with `.convertFromSnakeCase`.

---

# File Map

## Services
| File | System |
|------|--------|
| `SupabaseService.swift` | Supabase PostgREST client, typed DTOs |
| `SchemaConstants.swift` | Table/column name constants |
| `ExerciseFilterService.swift` | Filtering pipeline + safety scoring |
| `ModificationService.swift` | Substitution logic |
| `InjuryProfileService.swift` | InjuryTolerance + pre-filter scoring |
| `WorkoutGenerator.swift` | Workout assembly + prescription |
| `WorkoutEngine.swift` | Legacy full pipeline |
| `ExerciseRepository.swift` | Bundled JSON fallback |
| `InjuryFilter.swift` | Tag-based injury filtering |
| `InjuryDataLoader.swift` | Local injury data loading |

## Models
| File | Purpose |
|------|---------|
| `Exercise.swift` | Core exercise model |
| `Injury.swift` | Injury with bodyPart, severity |
| `User.swift` | User profile (Codable) |
| `Workout.swift` | Workout + WorkoutExercise |
| `Program.swift` | Multi-week program |
| `MovementProfile.swift` | MovementProfiles lookup |

## ViewModels
| File | View |
|------|------|
| `AppState.swift` | Global (all views) |
| `HomeViewModel.swift` | HomeView |
| `OnboardingViewModel.swift` | Onboarding flow |
| `BodyMapViewModel.swift` | Body map |
| `ProgramBuilderViewModel.swift` | Program creation |
| `ProgramViewModel.swift` | Program list |
| `ProfileViewModel.swift` | Profile |

## Views
| File | Screen |
|------|--------|
| `MainTabView.swift` | Tab bar container |
| `HomeView.swift` | Home tab |
| `BodySelectionView.swift` | Train tab (body map) |
| `GeneratedWorkoutView.swift` | Workout preview |
| `ActiveWorkoutView.swift` | Interactive workout session |
| `ProfileView.swift` | You tab |
| `OnboardingContainerView.swift` | Onboarding flow |
