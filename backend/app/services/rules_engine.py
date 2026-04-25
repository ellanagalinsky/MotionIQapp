"""
Rules engine — deterministic program builder.
Creates a structured workout template using only safe exercises.
This runs before AI and also serves as the fallback if AI is unavailable.
"""

from app.models.exercise import Exercise
from app.schemas.program import ProgramGenerateRequest


# Goal → sets/reps/rest configuration
GOAL_CONFIG = {
    "strength":       {"sets": 5, "reps": "3-5",   "rest": 180},
    "hypertrophy":    {"sets": 4, "reps": "8-12",  "rest": 90},
    "endurance":      {"sets": 3, "reps": "15-20", "rest": 45},
    "weight_loss":    {"sets": 3, "reps": "12-15", "rest": 60},
    "mobility":       {"sets": 3, "reps": "10-15", "rest": 60},
    "rehabilitation": {"sets": 3, "reps": "12-15", "rest": 60},
}


def build_template_program(
    request: ProgramGenerateRequest,
    exercises: list[Exercise],
    rehab_exercises: list[Exercise],
) -> dict:
    """
    Build a full program template using deterministic rules.
    Returns the same dict shape that the AI generator returns.
    """
    config = GOAL_CONFIG.get(request.goal, GOAL_CONFIG["hypertrophy"])
    split = _determine_split(request.days_per_week)

    # Categorize exercises
    compounds = [e for e in exercises if e.movement_type == "compound"]
    isolations = [e for e in exercises if e.movement_type == "isolation"]
    cardio_list = [e for e in exercises if e.movement_type == "cardio"]
    mobility_list = [e for e in exercises if e.movement_type in ("mobility", "rehab")]

    # Build weeks (generate 2 template weeks; the rest follow the pattern)
    weeks = []
    for week_num in range(1, min(request.length_weeks + 1, 3)):
        workouts = []
        for day_num, day_info in enumerate(split["days"], 1):
            day_name = day_info["name"]
            target_muscles = day_info.get("muscles", [])

            day_exercises = _pick_exercises_for_day(
                compounds=compounds,
                isolations=isolations,
                rehab_exercises=rehab_exercises,
                target_muscles=target_muscles,
                config=config,
                day_num=day_num,
                week_num=week_num,
            )

            workouts.append({
                "day_number": day_num,
                "name": day_name,
                "exercises": day_exercises,
            })

        weeks.append({"week_number": week_num, "workouts": workouts})

    goal_label = request.goal.replace("_", " ").title()
    return {
        "name": f"{goal_label} {request.length_weeks}-Week Program",
        "weekly_split": split["weekly_split"],
        "weeks": weeks,
    }


def _determine_split(days_per_week: int) -> dict:
    """Pick the best training split based on available days."""
    if days_per_week <= 3:
        return {
            "type": "full_body",
            "weekly_split": {
                "monday": "Full Body A", "tuesday": "Rest",
                "wednesday": "Full Body B", "thursday": "Rest",
                "friday": "Full Body C", "saturday": "Rest", "sunday": "Rest",
            },
            "days": [
                {"name": "Full Body A", "muscles": ["chest", "back", "legs", "shoulders"]},
                {"name": "Full Body B", "muscles": ["chest", "back", "legs", "arms"]},
                {"name": "Full Body C", "muscles": ["back", "legs", "shoulders", "core"]},
            ][:days_per_week],
        }
    elif days_per_week == 4:
        return {
            "type": "upper_lower",
            "weekly_split": {
                "monday": "Upper A", "tuesday": "Lower A",
                "wednesday": "Rest", "thursday": "Upper B",
                "friday": "Lower B", "saturday": "Rest", "sunday": "Rest",
            },
            "days": [
                {"name": "Upper A", "muscles": ["chest", "back", "shoulders", "biceps", "triceps"]},
                {"name": "Lower A", "muscles": ["quads", "hamstrings", "glutes", "calves"]},
                {"name": "Upper B", "muscles": ["chest", "back", "shoulders", "biceps", "triceps"]},
                {"name": "Lower B", "muscles": ["quads", "hamstrings", "glutes", "calves"]},
            ],
        }
    else:
        return {
            "type": "push_pull_legs",
            "weekly_split": {
                "monday": "Push", "tuesday": "Pull", "wednesday": "Legs",
                "thursday": "Rest", "friday": "Push", "saturday": "Pull", "sunday": "Rest",
            },
            "days": [
                {"name": "Push", "muscles": ["chest", "shoulders", "triceps"]},
                {"name": "Pull", "muscles": ["back", "biceps", "rear_delts"]},
                {"name": "Legs", "muscles": ["quads", "hamstrings", "glutes", "calves"]},
                {"name": "Push B", "muscles": ["chest", "shoulders", "triceps"]},
                {"name": "Pull B", "muscles": ["back", "biceps", "rear_delts"]},
            ][:days_per_week],
        }


def _pick_exercises_for_day(
    compounds: list[Exercise],
    isolations: list[Exercise],
    rehab_exercises: list[Exercise],
    target_muscles: list[str],
    config: dict,
    day_num: int,
    week_num: int,
) -> list[dict]:
    """Pick exercises for a single training day."""
    selected = []
    target_set = set(target_muscles)

    # Pick 2-3 compounds that hit target muscles
    matching_compounds = [
        e for e in compounds
        if target_set & set(e.primary_muscles or [])
    ]
    # Rotate selection based on day_num to vary across days
    offset = (day_num - 1 + (week_num - 1) * 2) % max(len(matching_compounds), 1)
    for ex in matching_compounds[offset:offset + 3]:
        selected.append({
            "exercise_name": ex.name,
            "sets": config["sets"],
            "reps": config["reps"],
            "rest_seconds": config["rest"],
        })

    # Pick 2-3 isolations
    matching_isolations = [
        e for e in isolations
        if target_set & set(e.primary_muscles or [])
    ]
    iso_offset = (day_num - 1) % max(len(matching_isolations), 1)
    for ex in matching_isolations[iso_offset:iso_offset + 3]:
        selected.append({
            "exercise_name": ex.name,
            "sets": max(config["sets"] - 1, 2),
            "reps": config["reps"],
            "rest_seconds": max(config["rest"] - 30, 30),
        })

    # Add 1 rehab exercise if available
    if rehab_exercises:
        rehab_idx = (day_num - 1) % len(rehab_exercises)
        selected.append({
            "exercise_name": rehab_exercises[rehab_idx].name,
            "sets": 2,
            "reps": "10-15",
            "rest_seconds": 30,
        })

    return selected
