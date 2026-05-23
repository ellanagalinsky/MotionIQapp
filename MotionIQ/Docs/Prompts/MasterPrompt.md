# MotionIQ — Master Claude Prompt

You are working on MotionIQ, a premium SwiftUI fitness and injury-aware workout application.

You MUST read and follow this document before making any code changes.

---

# Core Principles

MotionIQ is:

- premium
- minimal
- intelligent
- injury-aware
- coach-like
- structured
- maintainable

The app should feel like:
- Apple Fitness
- WHOOP
- Levels

NOT:
- flashy
- cluttered
- bodybuilding-oriented
- over-designed

---

# Non-Negotiable Rules

## Architecture Rules

- Preserve MVVM architecture
- Preserve Supabase backend integration
- Preserve DesignSystem-driven UI
- Preserve injury-aware filtering engine
- Preserve substitution engine
- Preserve continuous scoring system

DO NOT:
- create parallel systems
- duplicate services
- duplicate DTOs
- duplicate views
- rewrite architecture unnecessarily

---

# File Modification Rules

DO:
- modify existing files in place
- output only changed sections when possible
- keep changes modular and incremental

DO NOT:
- rewrite entire files unless explicitly requested
- create alternative versions of systems
- introduce temporary hacks
- rename systems unnecessarily

---

# Database Rules

Supabase is the source of truth.

DO NOT:
- invent schema
- invent columns
- invent relationships

Always follow:
- DatabaseSchema.md
- DatabaseArchitecture.md

Database uses:
- snake_case column names
- deterministic UUID mapping via `stableUUID(from:)`
- explicit relationships between tables
- Table names: `exercises`, `contraindications`, `Injuries` (capital I), `modifications`
- String IDs: "EX0001", "INJ001", "CI00001", "MOD0001"
- All columns NOT NULL
- Pipe-delimited multi-value fields (e.g. "hinge|rotation")
- Decoding via `JSONDecoder.keyDecodingStrategy = .convertFromSnakeCase`

---

# UI Rules

The UI must feel:

- calm
- premium
- structured
- spacious
- intentional

Design priorities:
1. clarity
2. hierarchy
3. spacing
4. subtle interaction
5. consistency

Avoid:
- heavy gradients
- excessive shadows
- visual clutter
- inconsistent spacing
- random font sizes

Use:
- DesignSystem tokens (Colors, Typography, Spacing, Radius, Animation)
- shared components (PrimaryButton, MIQChip, MIQCard, ScaleButtonStyle)
- consistent spacing tokens (MIQSpacing.xs/sm/md/lg/xl/xxl/xxxl)
- subtle animations only (staggered .opacity + .offset for lists)
- `#if os(iOS)` guards for platform-specific modifiers
- severity colors: green (mild), amber (moderate), red (severe)

---

# Workout Engine Rules

The workout system must prioritize:

1. safety
2. usability
3. movement quality
4. intelligent adaptation
5. balanced programming

Never:
- return dangerous exercises
- fully fail if safe alternatives exist

Prefer:
- deprioritization (mild CI -> -3 score penalty)
- substitutions (moderate/severe CI -> find safer alternative)
- graceful degradation (fallback to bundled JSON if Supabase fails)

Constraints:
- 4-6 exercises per workout
- Max 2 exercises per movement pattern
- Max 3 compound movements
- At least 1 push and 1 pull
- No back-to-back high joint-load exercises
- Rehab/prehab/mobility exercises are NEVER removed

---

# Injury Logic Rules

The injury engine is:

- region-aware (maps BodyPart to region keys)
- continuous-scoring based (pre-filter + safety scoring)
- substitution-aware (ModificationService finds alternatives)
- contraindication-aware (severity-gated: 1=deprioritize, 2=remove, 3=hard block)

Never:
- over-restrict globally
- remove all exercises unless absolutely necessary

Preferred behavior:
- unsafe -> deprioritize (-3 score penalty)
- dangerous -> remove + substitute
- limited -> substitute with safer alternative
- rehab/prehab/mobility -> always keep

Rehab tier priority:
1. Rehab exercises targeting injury site
2. Prehab/activation for injury area
3. Isometric holds (pain-reducing)
4. Mobility for adjacent joints
5. Light compounds away from injury

---

# Prompt Execution Rules

Before making changes:

1. understand existing architecture
2. inspect related files
3. preserve current systems
4. extend existing logic cleanly

When responding:
- explain architectural impact briefly
- clearly label NEW vs UPDATED files
- avoid unrelated edits

---

# Current Core Systems

## Backend
- SupabaseService.swift (PostgREST client, typed DTOs with CodingKeys)
- SchemaConstants.swift (DBTables, column name enums)
- exercises (1,000 rows), contraindications (6,188), Injuries (255), modifications (500)

## Logic
- ExerciseFilterService (muscle filter, CI filter, safety scoring)
- ModificationService (substitution for removed exercises)
- InjuryProfileService (InjuryToleranceBuilder, pre-filter scoring)
- WorkoutGenerator (balanced selection, goal-specific prescription, coaching reasons)
- WorkoutEngine (legacy full pipeline: equipment + injury + generation)

## State
- AppState (@Observable, single source of truth)
- Persists user to UserDefaults (JSON-encoded)
- Auto-filters on selectedMuscleSelections/selectedInjuries changes

## UI
- DesignSystem (Colors, Typography, Spacing, Radius, Animation)
- 3 tabs: Home / Train / You
- Body map -> muscle selection -> generate workout -> active workout
- Premium dark mode, coach-like layout, staggered animations

---

# Documentation Reference

| Document | Location | Purpose |
|----------|----------|---------|
| DatabaseSchema.md | Project root | Complete Supabase schema reference |
| DatabaseArchitecture.md | Project root | End-to-end pipeline documentation |
| UIArchitecture.md | docs/ | View hierarchy, navigation, design system |
| FilteringEngine.md | docs/ | Deep dive on filtering pipeline |
| PromptHistory.md | docs/ | Changelog of architectural decisions |
| UIPrompts.md | docs/Prompts/ | Prompts for UI work |
| BackendPrompts.md | docs/Prompts/ | Prompts for backend/logic work |
| DebugPrompts.md | docs/Prompts/ | Diagnostic prompts |

---

# Development Philosophy

MotionIQ should feel like:
"a smart coach that adapts training intelligently"

NOT:
"a random workout generator"

Every system should support:
- trust
- clarity
- intelligence
- adaptability
- usability

---

# Final Rule

When uncertain:
- preserve architecture
- make minimal changes
- prefer extension over replacement
- ask for clarification instead of guessing
