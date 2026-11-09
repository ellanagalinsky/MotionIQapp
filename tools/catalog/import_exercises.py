#!/usr/bin/env python3
"""Add or update exercises in MotionIQ's Supabase catalog from a CSV file.

    python3 tools/catalog/import_exercises.py my_exercises.csv            # check + preview
    python3 tools/catalog/import_exercises.py my_exercises.csv --apply    # write to Supabase

Fill in tools/catalog/exercises_template.csv (see tools/catalog/README.md for
every column and the allowed values; tools/catalog/examples.csv shows one
finished row per kind). The script checks every row against the catalog's own
vocabulary, assigns ids, fills defaults, and shows what it would write. It
writes nothing unless --apply is given, and nothing at all if any row fails.

Credentials come from tools/catalog/.env (or tools/exercise-videos/.env):
SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY. Both files are git-ignored.
"""

from __future__ import annotations

import argparse
import csv
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ENV_CANDIDATES = [HERE / ".env", HERE.parent / "exercise-videos" / ".env"]

# ---------------------------------------------------------------------------
# Vocabulary. These mirror what the app and the program planner match on.
# ---------------------------------------------------------------------------

PATTERNS = {
    "squat", "hinge", "lunge", "push", "pull", "overhead_press", "carry",
    "rotation", "anti_rotation", "isometric_stability", "mobility", "gait_locomotion",
}
TYPES = {"strength", "rehab", "prehab", "isometric", "mobility", "plyometric"}
THERAPEUTIC_TYPES = {"rehab", "prehab", "isometric", "mobility"}
SPLITS = {"push", "pull", "lower", "core", "mobility", "rehab"}
SPLIT_FOR_PATTERN = {
    "push": "push", "overhead_press": "push",
    "pull": "pull",
    "squat": "lower", "hinge": "lower", "lunge": "lower", "gait_locomotion": "lower",
    "carry": "core", "rotation": "core", "anti_rotation": "core", "isometric_stability": "core",
    "mobility": "mobility",
}
# Lower-case tokens; the app matches equipment by substring after turning "_" into " ".
EQUIPMENT = {
    "bodyweight", "barbell", "dumbbell", "kettlebell", "cable_machine", "machine",
    "resistance_band", "pull_up_bar", "rings", "landmine", "trap_bar", "ez_bar",
    "trx_suspension", "bench", "box", "rack", "medicine_ball", "stability_ball",
    "bosu", "foam_roller", "sled", "smith_machine", "battle_rope", "weight_plate",
}
REGIONS = {
    "abdominal", "achilles", "ankle", "cervical", "core", "elbow", "foot", "general",
    "hamstring", "hip", "knee", "lower_back", "shoulder", "thoracic", "wrist",
}
PHASES = {"acute", "subacute", "return_to_function", "return_to_sport"}
LOAD_COLUMNS = [
    "cervical_load", "lumbar_load", "axial_compression", "shoulder_load",
    "impact_load", "stability_demand", "balance_complexity",
]
# Fallback muscle keys, used when the live catalog cannot be read.
MUSCLES_FALLBACK = {
    "adductors", "anterior_deltoid", "biceps", "brachialis", "calves", "chest", "core",
    "deep_neck_flexors", "deltoids", "erector_spinae", "forearm_flexors", "gastrocnemius",
    "glutes", "gluteus_maximus", "gluteus_medius", "hamstrings", "hip_flexors",
    "hip_external_rotators", "infraspinatus", "lats", "lower_back", "lower_trapezius",
    "multifidus", "obliques", "pectoralis_major", "quadratus_lumborum", "quadriceps",
    "rear_deltoids", "rectus_abdominis", "rhomboids", "rotator_cuff", "serratus_anterior",
    "shoulders", "soleus", "tibialis_anterior", "tibialis_posterior",
    "transverse_abdominis", "trapezius", "triceps", "upper_back", "upper_trapezius",
    "wrist_extensors", "wrist_flexors",
}

ACCEPTED_COLUMNS = [
    "exercise_id", "name", "primary_muscle", "secondary_muscles", "movement_pattern",
    "equipment", "exercise_type", "strength_tier", "split_focus", "default_sets",
    "default_reps_or_duration", "unilateral", "body_region", "rehab_phase",
    "clinical_notes", "is_rehab", "is_prehab", *LOAD_COLUMNS,
]
REQUIRED_COLUMNS = ["name", "primary_muscle", "movement_pattern", "equipment", "exercise_type"]

TRUE_WORDS = {"true", "yes", "y", "1"}
FALSE_WORDS = {"false", "no", "n", "0", ""}


# ---------------------------------------------------------------------------
# Supabase
# ---------------------------------------------------------------------------

def load_env(explicit: str | None) -> dict[str, str]:
    paths = [Path(explicit)] if explicit else ENV_CANDIDATES
    values: dict[str, str] = {}
    for path in paths:
        if not path.exists():
            continue
        for line in path.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, _, value = line.partition("=")
            values.setdefault(key.strip(), value.strip().strip('"').strip("'"))
        break
    for key in ("SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY"):
        if os.environ.get(key):
            values[key] = os.environ[key]
    missing = [k for k in ("SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY") if not values.get(k)]
    if missing:
        where = explicit or " or ".join(str(p) for p in ENV_CANDIDATES)
        sys.exit(f"Missing {', '.join(missing)} in {where}")
    return values


class Catalog:
    def __init__(self, env: dict[str, str]):
        self.url = env["SUPABASE_URL"].rstrip("/")
        self.key = env["SUPABASE_SERVICE_ROLE_KEY"]

    def _request(self, path: str, method: str = "GET", body=None, prefer: str | None = None):
        headers = {
            "apikey": self.key,
            "Authorization": f"Bearer {self.key}",
            "Content-Type": "application/json",
        }
        if prefer:
            headers["Prefer"] = prefer
        data = json.dumps(body).encode() if body is not None else None
        request = urllib.request.Request(f"{self.url}/rest/v1/{path}", data=data, method=method, headers=headers)
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                raw = response.read()
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as error:
            detail = error.read().decode(errors="replace")
            sys.exit(f"Supabase {method} {path} failed ({error.code}): {detail}")

    def fetch_all(self, select: str) -> list[dict]:
        """PostgREST caps a response at 1,000 rows, so page through."""
        rows: list[dict] = []
        page = 1000
        offset = 0
        while True:
            chunk = self._request(f"exercises?select={select}&limit={page}&offset={offset}")
            rows.extend(chunk)
            if len(chunk) < page:
                return rows
            offset += page

    def upsert(self, records: list[dict]) -> None:
        self._request(
            "exercises?on_conflict=exercise_id", method="POST", body=records,
            prefer="resolution=merge-duplicates,return=minimal",
        )


# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------

def name_key(name: str) -> str:
    """Same normalisation the app uses to spot near-duplicate names."""
    key = name.lower()
    for token in ["with resistance band", "with band", "resistance band", "banded", "band", "(", ")", "-"]:
        key = key.replace(token, " ")
    return " ".join(key.split())


def slug(value: str) -> str:
    return re.sub(r"[\s\-]+", "_", value.strip().lower())


def parse_bool(value: str, field: str, errors: list[str]) -> bool:
    v = value.strip().lower()
    if v in TRUE_WORDS:
        return True
    if v in FALSE_WORDS:
        return False
    errors.append(f"{field} must be true or false, not {value!r}")
    return False


def parse_int(value: str, field: str, lo: int, hi: int, errors: list[str]) -> int | None:
    v = value.strip()
    if v == "":
        return None
    try:
        number = int(float(v))
    except ValueError:
        errors.append(f"{field} must be a whole number between {lo} and {hi}, not {value!r}")
        return None
    if not lo <= number <= hi:
        errors.append(f"{field} must be between {lo} and {hi}, not {number}")
        return None
    return number


class IdAllocator:
    def __init__(self, existing_ids: set[str]):
        self.taken = set(existing_ids)

    def _next(self, pattern: str, template: str) -> str:
        used = {int(m.group(1)) for value in self.taken if (m := re.fullmatch(pattern, value))}
        number = (max(used) + 1) if used else 1
        new_id = template % number
        self.taken.add(new_id)
        return new_id

    def allocate(self, exercise_type: str, body_region: str | None) -> str:
        if exercise_type == "rehab":
            region = (body_region or "general").upper()
            return self._next(rf"REHAB_{region}_(\d{{3}})", f"REHAB_{region}_%03d")
        if exercise_type == "prehab":
            return self._next(r"PRE(\d{3})", "PRE%03d")
        return self._next(r"EX(\d{4})", "EX%04d")


def validate_row(
    index: int,
    row: dict[str, str],
    existing: dict[str, dict],
    existing_by_key: dict[str, str],
    muscles: set[str],
    allocator: IdAllocator,
    seen_keys: dict[str, int],
    allow_new_muscles: bool,
    stage: str | None,
) -> tuple[dict | None, list[str], list[str]]:
    errors: list[str] = []
    notes: list[str] = []
    get = lambda field: (row.get(field) or "").strip()  # noqa: E731

    for field in REQUIRED_COLUMNS:
        if not get(field):
            errors.append(f"{field} is required")

    name = " ".join(get("name").split())
    key = name_key(name)
    if key:
        if key in seen_keys:
            errors.append(f"duplicate of row {seen_keys[key]} in this file ({name!r})")
        seen_keys.setdefault(key, index)

    exercise_type = get("exercise_type").lower()
    if exercise_type and exercise_type not in TYPES:
        errors.append(f"exercise_type must be one of {sorted(TYPES)}, not {exercise_type!r}")

    pattern = slug(get("movement_pattern"))
    if pattern and pattern not in PATTERNS:
        errors.append(f"movement_pattern must be one of {sorted(PATTERNS)}, not {pattern!r}")

    def check_muscle(value: str, field: str) -> str:
        m = slug(value)
        if m not in muscles:
            if allow_new_muscles:
                notes.append(f"new muscle key {m!r} (added to the vocabulary)")
                muscles.add(m)
            else:
                errors.append(f"{field} {m!r} is not a catalog muscle key (run with --allow-new-muscles to add it)")
        return m

    primary = check_muscle(get("primary_muscle"), "primary_muscle") if get("primary_muscle") else ""
    secondary = [check_muscle(v, "secondary_muscles") for v in get("secondary_muscles").split(",") if v.strip()]

    equipment = [slug(v) for v in get("equipment").split(",") if v.strip()]
    for token in equipment:
        if token not in EQUIPMENT:
            errors.append(f"equipment {token!r} is not a known token; use one of {sorted(EQUIPMENT)}")

    tier = parse_int(get("strength_tier"), "strength_tier", 1, 4, errors)
    if exercise_type == "strength" and get("strength_tier") == "":
        errors.append("strength_tier is required for strength rows (1 main lift, 2 secondary, 3 accessory, 4 regression)")

    updating = bool(get("exercise_id")) and get("exercise_id").upper() in existing

    split = slug(get("split_focus")) or None
    if split and split not in SPLITS:
        errors.append(f"split_focus must be one of {sorted(SPLITS)}, not {split!r}")
    if split is None and pattern in SPLIT_FOR_PATTERN:
        split = "rehab" if exercise_type == "rehab" else SPLIT_FOR_PATTERN[pattern]
        if not updating:
            notes.append(f"split_focus defaulted to {split}")

    sets = parse_int(get("default_sets"), "default_sets", 1, 10, errors)
    reps = get("default_reps_or_duration") or None
    if exercise_type in THERAPEUTIC_TYPES and (sets is None or reps is None):
        errors.append("default_sets and default_reps_or_duration are required for rehab, prehab, isometric and mobility rows")

    unilateral = parse_bool(get("unilateral"), "unilateral", errors)
    is_rehab = parse_bool(get("is_rehab"), "is_rehab", errors) if get("is_rehab") else exercise_type == "rehab"
    is_prehab = parse_bool(get("is_prehab"), "is_prehab", errors) if get("is_prehab") else exercise_type == "prehab"

    region = slug(get("body_region")) or None
    if region and region not in REGIONS:
        errors.append(f"body_region must be one of {sorted(REGIONS)}, not {region!r}")
    phase = slug(get("rehab_phase")) or None
    if phase and phase not in PHASES:
        errors.append(f"rehab_phase must be one of {sorted(PHASES)}, not {phase!r}")
    if exercise_type in {"rehab", "prehab"} and region is None:
        errors.append("body_region is required for rehab and prehab rows")
    if exercise_type == "rehab" and phase is None:
        errors.append("rehab_phase is required for rehab rows (acute, subacute, return_to_function, return_to_sport)")

    loads = {column: parse_int(get(column), column, 0, 10, errors) for column in LOAD_COLUMNS}
    if all(v is None for v in loads.values()) and not updating:
        notes.append("no load scores: the app will derive them from pattern and equipment")

    exercise_id = get("exercise_id").upper()
    if exercise_id:
        if exercise_id in existing:
            notes.append(f"updates existing row {exercise_id} ({existing[exercise_id]['name']!r})")
        elif not re.fullmatch(r"EX\d{4}|PRE\d{3}|REHAB_[A-Z_]+_\d{3}", exercise_id):
            errors.append(f"exercise_id {exercise_id!r} must look like EX0001, PRE001 or REHAB_KNEE_001")
        if exercise_type == "prehab" and not exercise_id.startswith("PRE"):
            errors.append("prehab rows need an id starting with PRE (the app fetches prehab rows by that prefix)")
    else:
        if key in existing_by_key:
            errors.append(
                f"{name!r} is already in the catalog as {existing_by_key[key]}; put that id in exercise_id to update it"
            )

    if errors:
        return None, errors, notes

    if not exercise_id:
        exercise_id = allocator.allocate(exercise_type, region)

    record = {
        "exercise_id": exercise_id,
        "name": name,
        "primary_muscle": primary,
        "secondary_muscles": ", ".join(secondary) if secondary else None,
        "movement_pattern": pattern,
        "equipment": ", ".join(equipment),
        "exercise_type": exercise_type,
        "strength_tier": tier,
        "split_focus": split,
        "default_sets": sets,
        "default_reps_or_duration": reps,
        "unilateral": unilateral,
        "is_rehab": is_rehab,
        "is_prehab": is_prehab,
        "body_region": region,
        "rehab_phase": phase,
        "clinical_notes": get("clinical_notes") or None,
        "stage": stage,
        **loads,
    }
    if updating:
        # A blank cell on an update keeps the catalog's current value instead
        # of wiping it; only exercise_id and the type-derived flags always go.
        blank = {field for field in ACCEPTED_COLUMNS if not get(field)}
        keep_always = {"exercise_id", "is_rehab", "is_prehab"}
        record = {k: v for k, v in record.items() if k in keep_always or k not in blank}
        if stage is None:
            record.pop("stage", None)
        changed = sorted(k for k in record if k not in keep_always)
        notes.append("writes only: " + ", ".join(changed) + "; blank columns keep their current values")
    return record, errors, notes


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as handle:
        reader = csv.DictReader(handle)
        headers = [h.strip() for h in (reader.fieldnames or [])]
        unknown = [h for h in headers if h and h not in ACCEPTED_COLUMNS]
        if unknown:
            sys.exit(f"Unknown column(s) {unknown}. Accepted columns: {ACCEPTED_COLUMNS}")
        missing = [h for h in REQUIRED_COLUMNS if h not in headers]
        if missing:
            sys.exit(f"Missing required column(s) {missing}")
        rows = []
        for raw in reader:
            row = {(k or "").strip(): (v or "") for k, v in raw.items()}
            if any(v.strip() for v in row.values()):
                rows.append(row)
        return rows


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("csv", help="CSV file to import (start from exercises_template.csv)")
    parser.add_argument("--apply", action="store_true", help="write the rows to Supabase (default: check and preview only)")
    parser.add_argument("--env", help="path to a .env file with SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY")
    parser.add_argument("--allow-new-muscles", action="store_true", help="accept muscle keys the catalog has not used before")
    parser.add_argument("--stage", help=argparse.SUPPRESS)  # rows with a stage are hidden from the app; used for tests
    args = parser.parse_args()

    rows = read_csv(Path(args.csv))
    if not rows:
        sys.exit("The CSV has no rows to import.")

    catalog = Catalog(load_env(args.env))
    print("Reading the current catalog…", flush=True)
    existing_rows = catalog.fetch_all("exercise_id,name,primary_muscle,secondary_muscles")
    existing = {r["exercise_id"]: r for r in existing_rows}
    existing_by_key = {name_key(r["name"]): r["exercise_id"] for r in existing_rows if r.get("name")}
    muscles = set(MUSCLES_FALLBACK)
    for r in existing_rows:
        if r.get("primary_muscle"):
            muscles.add(slug(r["primary_muscle"]))
        for m in (r.get("secondary_muscles") or "").split(","):
            if m.strip():
                muscles.add(slug(m))
    print(f"{len(existing_rows)} rows in the catalog, {len(muscles)} muscle keys.\n")

    allocator = IdAllocator(set(existing))
    seen_keys: dict[str, int] = {}
    records: list[dict] = []
    failures = 0
    for index, row in enumerate(rows, start=2):  # row 1 is the header
        record, errors, notes = validate_row(
            index, row, existing, existing_by_key, muscles, allocator, seen_keys, args.allow_new_muscles, args.stage,
        )
        label = (row.get("name") or "").strip() or "(no name)"
        if errors:
            failures += 1
            print(f"ROW {index}  {label}")
            for error in errors:
                print(f"    ✗ {error}")
        else:
            assert record is not None
            records.append(record)
            if "strength_tier" not in record:
                tier = "tier kept"
            elif record["strength_tier"]:
                tier = f"tier {record['strength_tier']}"
            else:
                tier = "no tier"
            split = record.get("split_focus", "split kept")
            print(f"ROW {index}  {record['exercise_id']}  {record['name']}")
            print(f"    {record['exercise_type']} · {record['movement_pattern']} · {split} · {tier} · {record['equipment']}")
        for note in notes:
            print(f"    · {note}")

    print()
    if failures:
        sys.exit(f"{failures} row(s) need fixing. Nothing was written.")
    if not args.apply:
        print(f"{len(records)} row(s) are ready. Re-run with --apply to write them.")
        return
    catalog.upsert(records)
    print(f"Wrote {len(records)} row(s) to Supabase. The app picks them up on its next launch.")


if __name__ == "__main__":
    main()
