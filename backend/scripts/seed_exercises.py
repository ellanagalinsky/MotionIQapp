"""
Seed script: loads exercise_data.json and populates the exercises
and exercise_contraindications tables using raw asyncpg (no SQLAlchemy).

Usage:
    cd backend
    python3 -m scripts.seed_exercises

Run this once after setting up the database.
"""

import asyncio
import json
import os
import sys
import uuid

# Add parent dir to path so dotenv works
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import asyncpg
from dotenv import load_dotenv

load_dotenv()


# ── Mapping: JSON category → movement_type ──
def resolve_movement_type(entry: dict) -> str:
    tags = entry.get("movement_tags", []) or []
    category = entry.get("category", "").lower()

    if category == "rehab":
        return "rehab"
    if category == "mobility":
        return "mobility"
    if "compound" in tags:
        return "compound"
    if "isolation" in tags:
        return "isolation"
    if "plyometric" in tags:
        return "plyometric"
    if "isometric" in tags:
        return "isometric"
    if "cardio" in tags or category == "full body":
        return "compound"
    return "compound"


# ── Mapping: contraindication text → (body_part, min_severity) ──
CONTRA_MAP = {
    "shoulder impingement":     ("shoulder", "mild"),
    "shoulder injuries":        ("shoulder", "moderate"),
    "shoulder issues":          ("shoulder", "moderate"),
    "shoulder instability":     ("shoulder", "moderate"),
    "shoulder mobility issues": ("shoulder", "mild"),
    "acute shoulder injury":    ("shoulder", "severe"),
    "acute rotator cuff tear":  ("shoulder", "severe"),
    "rotator cuff tears":       ("shoulder", "severe"),
    "ac joint issues":          ("shoulder", "moderate"),
    "elbow pain":               ("elbow", "mild"),
    "elbow tendinopathy":       ("elbow", "moderate"),
    "elbow hyperextension":     ("elbow", "moderate"),
    "distal bicep issues":      ("elbow", "moderate"),
    "bicep tendon issues":      ("elbow", "moderate"),
    "wrist pain":               ("wrist", "mild"),
    "wrist mobility issues":    ("wrist", "mild"),
    "grip issues":              ("wrist", "mild"),
    "neck issues":              ("neck", "moderate"),
    "neck pain":                ("neck", "mild"),
    "neck injury":              ("neck", "severe"),
    "cervical disc issues":     ("neck", "moderate"),
    "lower back issues":        ("lower_back", "mild"),
    "lower back pain":          ("lower_back", "mild"),
    "lower back pain (rounding)": ("lower_back", "mild"),
    "acute lower back pain":    ("lower_back", "severe"),
    "lumbar disc issues":       ("lower_back", "moderate"),
    "lumbar instability":       ("lower_back", "moderate"),
    "acute spinal fractures":   ("lower_back", "severe"),
    "acute thoracic pain":      ("upper_back", "severe"),
    "sacroiliac pain":          ("lower_back", "moderate"),
    "knee pain":                ("knee", "mild"),
    "acute knee pain":          ("knee", "severe"),
    "acl issues":               ("knee", "moderate"),
    "patellar tendinopathy":    ("knee", "moderate"),
    "it band issues":           ("knee", "moderate"),
    "hip impingement":          ("hip", "moderate"),
    "hip labral tears":         ("hip", "severe"),
    "hip flexor tightness":     ("hip", "mild"),
    "hip flexor issues":        ("hip", "mild"),
    "hip flexor strain":        ("hip", "moderate"),
    "acute hip flexor injury":  ("hip", "severe"),
    "acute hip pain":           ("hip", "severe"),
    "groin injuries":           ("hip", "moderate"),
    "hamstring tears":          ("hamstring", "severe"),
    "acute hamstring tear":     ("hamstring", "severe"),
    "acute hamstring tears":    ("hamstring", "severe"),
    "achilles issues":          ("ankle", "moderate"),
    "acute achilles injury":    ("ankle", "severe"),
    "acute achilles rupture":   ("ankle", "severe"),
    "acute shin splints (severe)": ("ankle", "severe"),
    "balance issues":           ("balance", "mild"),
    "high blood pressure":      (None, None),
    "none typically":           (None, None),
}


def is_rehab_or_prehab(entry: dict):
    category = entry.get("category", "").lower()
    tags = entry.get("movement_tags", []) or []
    is_rehab = category == "rehab" or "rehab" in tags
    is_prehab = category in ("rehab", "mobility") or "prehab" in tags
    return is_rehab, is_prehab


def parse_tags(raw):
    """Handle both string and list formats."""
    if isinstance(raw, str):
        return [t.strip() for t in raw.split(",") if t.strip()] if raw else []
    return raw or []


def parse_csv(raw):
    """Split comma-separated string to list."""
    if not raw:
        return []
    return [m.strip() for m in raw.split(",") if m.strip()]


def parse_equipment_csv(raw):
    if not raw:
        return ["Bodyweight"]
    return [e.strip() for e in raw.replace(" & ", ", ").split(",") if e.strip()]


CREATE_EXERCISES_TABLE = """
CREATE TABLE IF NOT EXISTS exercises (
    id VARCHAR(36) PRIMARY KEY,
    name VARCHAR(200) UNIQUE NOT NULL,
    category VARCHAR(50) DEFAULT '',
    movement_pattern VARCHAR(50) DEFAULT '',
    movement_type VARCHAR(20) DEFAULT 'compound',
    movement_tags JSONB DEFAULT '[]'::jsonb,
    injury_tags JSONB DEFAULT '[]'::jsonb,
    primary_muscles JSONB DEFAULT '[]'::jsonb,
    secondary_muscles JSONB DEFAULT '[]'::jsonb,
    equipment JSONB DEFAULT '[]'::jsonb,
    difficulty VARCHAR(20) DEFAULT 'Intermediate',
    unilateral BOOLEAN DEFAULT false,
    impact_level VARCHAR(20) DEFAULT 'Low',
    spinal_load VARCHAR(20) DEFAULT 'Low',
    contraindication_texts JSONB DEFAULT '[]'::jsonb,
    video_url VARCHAR(500),
    is_rehab BOOLEAN DEFAULT false,
    is_prehab BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
"""

CREATE_CONTRAS_TABLE = """
CREATE TABLE IF NOT EXISTS exercise_contraindications (
    id VARCHAR(36) PRIMARY KEY,
    exercise_id VARCHAR(36) REFERENCES exercises(id) ON DELETE CASCADE,
    body_part VARCHAR(50),
    min_severity VARCHAR(10) DEFAULT 'mild',
    reason TEXT
);
CREATE INDEX IF NOT EXISTS idx_contra_exercise_id ON exercise_contraindications(exercise_id);
CREATE INDEX IF NOT EXISTS idx_contra_body_part ON exercise_contraindications(body_part);
"""

INSERT_EXERCISE = """
INSERT INTO exercises (
    id, name, category, movement_pattern, movement_type,
    movement_tags, injury_tags, primary_muscles, secondary_muscles,
    equipment, difficulty, unilateral, impact_level, spinal_load,
    contraindication_texts, video_url, is_rehab, is_prehab
) VALUES (
    $1, $2, $3, $4, $5,
    $6::jsonb, $7::jsonb, $8::jsonb, $9::jsonb,
    $10::jsonb, $11, $12, $13, $14,
    $15::jsonb, $16, $17, $18
) ON CONFLICT (name) DO UPDATE SET
    category = EXCLUDED.category,
    movement_pattern = EXCLUDED.movement_pattern,
    movement_type = EXCLUDED.movement_type,
    movement_tags = EXCLUDED.movement_tags,
    injury_tags = EXCLUDED.injury_tags,
    primary_muscles = EXCLUDED.primary_muscles,
    secondary_muscles = EXCLUDED.secondary_muscles,
    equipment = EXCLUDED.equipment,
    difficulty = EXCLUDED.difficulty,
    unilateral = EXCLUDED.unilateral,
    impact_level = EXCLUDED.impact_level,
    spinal_load = EXCLUDED.spinal_load,
    contraindication_texts = EXCLUDED.contraindication_texts,
    video_url = EXCLUDED.video_url,
    is_rehab = EXCLUDED.is_rehab,
    is_prehab = EXCLUDED.is_prehab
RETURNING id;
"""

INSERT_CONTRA = """
INSERT INTO exercise_contraindications (id, exercise_id, body_part, min_severity, reason)
VALUES ($1, $2, $3, $4, $5);
"""


async def get_connection():
    """Connect using individual params to avoid URL-encoding issues with pooler."""
    from urllib.parse import unquote
    database_url = os.getenv("DATABASE_URL", "")
    # Strip scheme
    raw = database_url.replace("postgresql+asyncpg://", "").replace("postgresql://", "")
    user_pass, host_rest = raw.split("@", 1)
    user, password = user_pass.split(":", 1)
    password = unquote(password)
    host_port, database = host_rest.split("/", 1)
    host, port = host_port.rsplit(":", 1)
    print(f"Connecting to {host}:{port}/{database} as {user}...")
    return await asyncpg.connect(
        host=host, port=int(port), user=user, password=password,
        database=database, ssl="require", timeout=30, statement_cache_size=0,
    )


async def seed():
    json_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "exercise_data.json")

    with open(json_path) as f:
        data = json.load(f)

    exercises = data["exercises"]
    print(f"Loading {len(exercises)} exercises from exercise_data.json...")

    conn = await get_connection()
    print("Connected to database.")

    try:
        # Create tables
        await conn.execute(CREATE_EXERCISES_TABLE)
        await conn.execute(CREATE_CONTRAS_TABLE)
        print("Tables ready.")

        created = 0
        contras_created = 0

        for entry in exercises:
            is_rehab, is_prehab = is_rehab_or_prehab(entry)

            exercise_id = str(uuid.uuid4())
            movement_tags = parse_tags(entry.get("movement_tags", []))
            injury_tags = parse_tags(entry.get("injury_tags", []))
            primary_list = parse_csv(entry.get("primary_muscles", ""))
            secondary_list = parse_csv(entry.get("secondary_muscles", ""))
            equipment_list = parse_equipment_csv(entry.get("equipment", ""))
            contra_list = parse_csv(entry.get("contraindications", ""))

            row = await conn.fetchrow(
                INSERT_EXERCISE,
                exercise_id,
                entry["name"],
                entry.get("category", ""),
                entry.get("movement_pattern", ""),
                resolve_movement_type(entry),
                json.dumps(movement_tags),
                json.dumps(injury_tags),
                json.dumps(primary_list),
                json.dumps(secondary_list),
                json.dumps(equipment_list),
                entry.get("difficulty", "Intermediate"),
                entry.get("unilateral", "No").lower() == "yes",
                entry.get("impact_level", "Low"),
                entry.get("spinal_load", "Low"),
                json.dumps(contra_list),
                entry.get("video_url"),
                is_rehab,
                is_prehab,
            )
            actual_id = row["id"]
            created += 1

            # Parse contraindications
            contra_text = entry.get("contraindications", "")
            if contra_text and contra_text.strip():
                for raw_contra in contra_text.split(", "):
                    key = raw_contra.strip().lower()
                    if key in CONTRA_MAP:
                        body_part, min_severity = CONTRA_MAP[key]
                        if body_part is None:
                            continue
                        await conn.execute(
                            INSERT_CONTRA,
                            str(uuid.uuid4()),
                            actual_id,
                            body_part,
                            min_severity,
                            raw_contra.strip(),
                        )
                        contras_created += 1
                    else:
                        print(f"  Warning: unmapped contraindication '{raw_contra.strip()}' on '{entry['name']}'")

        print(f"Done: {created} exercises, {contras_created} contraindications.")
    finally:
        await conn.close()


if __name__ == "__main__":
    asyncio.run(seed())
