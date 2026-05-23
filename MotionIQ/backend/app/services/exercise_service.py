"""
Exercise service — fetches exercises and filters them by injury contraindications.

This is the core safety layer. It queries the exercise_contraindications table
to exclude any exercise that would be unsafe given the user's active injuries.
"""

from typing import Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.exercise import Exercise
from app.models.exercise_contraindication import ExerciseContraindication, SEVERITY_RANK
from app.models.injury import Injury


async def get_all_exercises(db: AsyncSession) -> list[Exercise]:
    """Fetch all exercises with their contraindications loaded."""
    result = await db.execute(
        select(Exercise)
        .options(selectinload(Exercise.contraindications))
        .order_by(Exercise.name)
    )
    return list(result.scalars().all())


async def get_safe_exercises(
    db: AsyncSession,
    user_id: str,
    equipment: Optional[list[str]] = None,
    max_difficulty: int = 5,
) -> list[Exercise]:
    """
    Return exercises that are safe for this user, given their active injuries.

    Algorithm:
    1. Load user's active injuries.
    2. Load all exercises with contraindications.
    3. For each exercise, check if ANY contraindication matches an active injury
       at or above the min_severity threshold.
    4. Filter by user's equipment.
    5. Filter by difficulty ceiling.
    """
    # Load active injuries for this user
    injury_result = await db.execute(
        select(Injury).where(Injury.user_id == user_id, Injury.is_active == True)
    )
    active_injuries = list(injury_result.scalars().all())

    # Build a map: body_part -> severity_rank
    injury_map: dict[str, int] = {}
    for inj in active_injuries:
        rank = SEVERITY_RANK.get(inj.severity, 1)
        key = inj.body_part
        # Keep the highest severity if multiple injuries on same part
        injury_map[key] = max(injury_map.get(key, 0), rank)

    # Load all exercises with contraindications
    all_exercises = await get_all_exercises(db)

    # Filter
    safe: list[Exercise] = []
    all_equipment = set(equipment or []) | {"bodyweight"}

    for ex in all_exercises:
        # Check difficulty
        if ex.difficulty > max_difficulty:
            continue

        # Check equipment — skip if exercise needs equipment user doesn't have
        needed = ex.equipment_needed or []
        if needed and not (set(needed) & all_equipment):
            continue

        # Check contraindications against active injuries
        is_contraindicated = False
        for contra in ex.contraindications:
            if contra.body_part in injury_map:
                user_severity_rank = injury_map[contra.body_part]
                contra_min_rank = SEVERITY_RANK.get(contra.min_severity, 1)
                if user_severity_rank >= contra_min_rank:
                    is_contraindicated = True
                    break

        if not is_contraindicated:
            safe.append(ex)

    return safe


async def get_rehab_exercises(
    db: AsyncSession,
    body_parts: list[str],
) -> list[Exercise]:
    """Get rehab/prehab exercises targeting specific injured body parts."""
    result = await db.execute(
        select(Exercise).where(
            (Exercise.is_rehab == True) | (Exercise.is_prehab == True)
        )
    )
    all_rehab = list(result.scalars().all())

    if not body_parts:
        return all_rehab

    target = set(body_parts)
    return [
        ex for ex in all_rehab
        if target & set(ex.primary_muscles or [])
    ]


async def count_contraindicated_exercises(
    db: AsyncSession,
    body_part: str,
    severity: str,
) -> int:
    """Count how many exercises are contraindicated for a given body_part + severity."""
    severity_rank = SEVERITY_RANK.get(severity, 1)

    result = await db.execute(
        select(ExerciseContraindication).where(
            ExerciseContraindication.body_part == body_part
        )
    )
    contras = list(result.scalars().all())

    return sum(
        1 for c in contras
        if SEVERITY_RANK.get(c.min_severity, 1) <= severity_rank
    )
