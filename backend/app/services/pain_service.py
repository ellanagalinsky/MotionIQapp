"""
Pain reporting service.
When a user reports new pain, we:
1. Create/update an injury record.
2. Check if their active program has now-contraindicated exercises.
3. Return impact summary.
"""

from typing import Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.injury import Injury
from app.models.program import Program
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.models.exercise_contraindication import ExerciseContraindication, SEVERITY_RANK
from app.schemas.pain import PainReportRequest, PainReportResponse


async def report_pain(
    db: AsyncSession,
    user_id: str,
    data: PainReportRequest,
) -> PainReportResponse:
    """
    Process a pain report:
    1. Upsert the injury (reactivate if already exists for same body_part+side).
    2. Scan active program for now-unsafe exercises.
    """
    # Check for existing injury on same body_part + side
    result = await db.execute(
        select(Injury).where(
            Injury.user_id == user_id,
            Injury.body_part == data.body_part,
            Injury.side == data.side,
        )
    )
    existing = result.scalar_one_or_none()

    if existing:
        existing.severity = data.severity
        existing.notes = data.notes
        existing.is_active = True
        injury = existing
    else:
        injury = Injury(
            user_id=user_id,
            body_part=data.body_part,
            side=data.side,
            severity=data.severity,
            notes=data.notes,
        )
        db.add(injury)

    await db.flush()

    # Check impact on active program
    exercises_removed = 0
    program_affected = False

    active_program = await _get_active_program(db, user_id)
    if active_program:
        exercises_removed = await _count_affected_exercises(
            db, active_program.id, data.body_part, data.severity
        )
        program_affected = exercises_removed > 0

    severity_label = data.severity.capitalize()
    return PainReportResponse(
        injury_id=injury.id,
        message=f"{severity_label} {data.body_part.replace('_', ' ')} injury recorded. "
                f"{'Your program will be adjusted.' if program_affected else 'No program impact.'}",
        exercises_removed=exercises_removed,
        program_affected=program_affected,
    )


async def _get_active_program(db: AsyncSession, user_id: str) -> Optional[Program]:
    result = await db.execute(
        select(Program).where(Program.user_id == user_id, Program.is_active == True)
    )
    return result.scalar_one_or_none()


async def _count_affected_exercises(
    db: AsyncSession,
    program_id: str,
    body_part: str,
    severity: str,
) -> int:
    """Count exercises in the active program that are now contraindicated."""
    severity_rank = SEVERITY_RANK.get(severity, 1)

    # Get all contraindications for this body_part
    contra_result = await db.execute(
        select(ExerciseContraindication.exercise_id).where(
            ExerciseContraindication.body_part == body_part
        )
    )
    contra_rows = list(contra_result.all())

    # Filter to those that apply at the user's severity
    affected_exercise_ids = set()
    for (exercise_id,) in contra_rows:
        # Re-fetch full contraindication to check min_severity
        c_result = await db.execute(
            select(ExerciseContraindication).where(
                ExerciseContraindication.exercise_id == exercise_id,
                ExerciseContraindication.body_part == body_part,
            )
        )
        for c in c_result.scalars().all():
            if SEVERITY_RANK.get(c.min_severity, 1) <= severity_rank:
                affected_exercise_ids.add(exercise_id)

    if not affected_exercise_ids:
        return 0

    # Count how many workout_exercises in this program use those exercises
    workout_result = await db.execute(
        select(Workout.id).where(Workout.program_id == program_id)
    )
    workout_ids = [row[0] for row in workout_result.all()]

    if not workout_ids:
        return 0

    count = 0
    for wid in workout_ids:
        we_result = await db.execute(
            select(WorkoutExercise).where(
                WorkoutExercise.workout_id == wid,
                WorkoutExercise.exercise_id.in_(affected_exercise_ids),
            )
        )
        count += len(list(we_result.scalars().all()))

    return count
