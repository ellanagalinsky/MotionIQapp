# Filtering Engine

## Goal

Generate safe, intelligent, injury-aware exercise pools.

---

# Pipeline

```
Exercises (1,000 from Supabase)
  |
  v
Pre-filter prioritization (InjuryTolerance bias scoring)
  |
  v
Muscle-group filtering (keep matching + rehab/prehab/mobility)
  |
  v
Contraindication filtering (severity-gated removal)
  |
  v
Substitution engine (safer alternatives for removed exercises)
  |
  v
Continuous scoring (multi-factor safety/relevance ranking)
  |
  v
Workout generation (balanced selection + prescription)
```

---

# Key Concepts

## Contraindications

Source: `contraindications` table (6,188 rows)

| Severity | DB Value | Action |
|----------|----------|--------|
| severe | 3 | hard remove, attempt substitution |
| moderate | 2 | remove, attempt substitution |
| mild | 1 | keep, -3 score penalty (deprioritize) |

Lookup: `contraindicationsByExercise[exercise.id.uuidString.lowercased()]`

Matching: `row.injuryId` compared against user's injured region keys, with reason-text fallback.

Exemptions: rehab, prehab, and mobility exercises are NEVER removed.

---

## Pre-Filter Prioritization

**File:** `InjuryProfileService.swift`

Runs BEFORE any filtering. Biases pool ordering toward safer exercises.

Built from user injuries via `InjuryToleranceBuilder`:
- `restrictedPatterns` -- movement patterns the injury restricts (e.g. squat, hinge)
- `preferredPatterns` -- inherently safe patterns (e.g. isometric_stability)
- `maxJointLoad` -- minimum load_tolerance across all injured regions
- `maxStabilityDemand` -- minimum stability_tolerance across all regions

Scoring:

| Factor | Points |
|--------|--------|
| Pattern is preferred (isometric, mobility) | +3 |
| Joint load = 1 (minimal stress) | +2 |
| Joint load = 2 (moderate) | +1 |
| Stability demand = 1 (machine/stable) | +1 |
| Pattern is restricted | -3 |
| Joint load exceeds tolerance | -2 per excess point |
| Stability exceeds tolerance | -1 per excess point |
| Unilateral + injured region | -1 |

---

## Continuous Scoring

**File:** `ExerciseFilterService.swift` (safetyScore)

Runs AFTER contraindication filter + substitution merge. Ranks every remaining exercise.

Factors:

| Condition | Points |
|-----------|--------|
| Primary muscles match target | +2 |
| Secondary muscles match target | +1 |
| Stable movement (machine/cable/isometric/low impact) | +2 |
| Involves instability or injured region | -2 |
| High joint load (>= 3) with injuries | -2 |
| High stability demand (>= 3) with injuries | -1 |
| Unilateral movement with injuries | -1 |
| Mild contraindication matching injured region | -3 |

### Stable Movement Criteria (any of):
- Equipment contains machine, cable, smith, sled
- Movement tags contain "machine" or "isometric"
- Low impact AND low spinal load

### Instability Criteria (any of):
- Unilateral exercise (balance demand)
- Explosive/power tags (with injuries)
- High spinal load with back muscles injured
- Exercise targets injured muscle group

---

## Substitution Logic

**File:** `ModificationService.swift`

Source: `modifications` table (500 rows)

Unsafe exercises (severity >= 2):
```
removed exercise
  |
  v
lookup: modifications where base_exercise_id matches
  |
  v
validate each candidate:
  - exists in exercise pool
  - not already in safe set
  - not itself contraindicated
  |
  v
rank candidates:
  1. lowest joint load (least stress)
  2. lowest stability demand (most controlled)
  3. alphabetical (deterministic tiebreaker)
  |
  v
pick best -> Substitution(exercise, originalName, reason)
```

Safety fields from modifications table:
- `load_change`: -2 (much lighter), -1 (lighter), 0 (same)
- `stability_change`: -1 (more stable), 0 (same)
- `applicable_movements`: pipe-delimited patterns the mod covers

---

## Muscle-Group Filter

**File:** `ExerciseFilterService.swift` (Step 1)

Keep exercise if:
- primary muscles match any selected muscle, OR
- secondary muscles match any selected muscle, OR
- exercise is rehab/prehab/mobility (always kept)

Auto-target: when no muscles selected but injuries exist, auto-targets muscle groups surrounding each injury site.

---

## Balanced Selection

**File:** `WorkoutGenerator.swift` (selectBalanced)

After scoring, selects 4-6 exercises with constraints:

| Rule | Constraint |
|------|-----------|
| Push/pull | At least 1 push and 1 pull |
| Pattern diversity | Max 2 exercises per movement pattern |
| Compound cap | Max 3 compound movements |
| Injury bias | Prefer exercises with no injured-muscle overlap |
| Load spreading | No back-to-back high joint-load (>= 3) exercises |

---

## Rehab Workout Generation

When goal is `.rehab` and injuries exist, a specialized PT-based pipeline runs:

| Tier | Type | Max Count | Prescription |
|------|------|-----------|-------------|
| 1 | Rehab targeting injury site | 2 | 2-3 x 10-15 |
| 2 | Prehab/activation for area | 2 | 2 x 12-15 |
| 3 | Isometric holds | 1 | 3-5 x 20-45 sec |
| 4 | Mobility work | 1 | 2 x 30 sec hold |
| 5 | Light compounds away from injury | fill to 5 | 2-3 x 8-15 |

Severity adjusts prescription:
- Severe: fewer sets, shorter holds (3 x 20-30 sec isometric)
- Mild/Moderate: more volume (5 x 30-45 sec isometric)

---

## Goal-Specific Prescription

| Goal | Exercises | Compound Rx | Isolation Rx |
|------|-----------|-------------|-------------|
| Strength | 5 | 4 x 5-8 | 3 x 6-8 |
| Hypertrophy | 6 | 4 x 8-12 | 3 x 10-12 |
| Conditioning | 6 | 3 x 12-20 | 3 x 15-20 |
| Rehab | 4 | 2 x 10-15 | 3 x 12-15 |

---

## Debug Logging

All stages print structured `[FilterDebug]` logs to console:

```
[FilterDebug] Total exercises loaded: 1000
[FilterDebug] After muscle filter: 127 (removed 873)
[FilterDebug] Removed by contraindications: 12
[FilterDebug] Substitutions added: 8
[FilterDebug] Final exercise count: 123
[FilterDebug] Top 5 exercises by safety score:
[FilterDebug]   Wall Sit Isometric Hold (score: 7)
```

Use `ExerciseFilterService().debugScoreBreakdown(for:)` for per-exercise scoring breakdown.

---

## File Reference

| File | Role |
|------|------|
| `ExerciseFilterService.swift` | Muscle filter, CI filter, safety scoring |
| `ModificationService.swift` | Substitution logic |
| `InjuryProfileService.swift` | InjuryTolerance + pre-filter scoring |
| `WorkoutGenerator.swift` | Balanced selection, prescription, reasons |
| `WorkoutEngine.swift` | Legacy full pipeline |
| `SupabaseService.swift` | Fetch + decode from Supabase |
| `SchemaConstants.swift` | Table/column constants |
