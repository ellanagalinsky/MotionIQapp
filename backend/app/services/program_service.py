"""
Program generation service.
Pipeline:
1. Fetch safe exercises for the user (injury-filtered).
2. Apply rules engine to build a structured split.
3. Send to AI for refinement.
4. Validate AI output and save to database.
"""

import logging
from typing import Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.program import Program
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.models.exercise import Exercise
from app.models.user import User
from app.schemas.program import ProgramGenerateRequest
from app.services.exercise_service import get_safe_exercises, get_rehab_exercises
from app.services.ai.generator import generate_program_with_ai
from app.services.rules_engine import build_template_program

logger = logging.getLogger(__name__)


async def generate_program(
    db: AsyncSession,
    user_id: str,
    request: ProgramGenerateRequest,
) -> Program:
    """
    Full generation pipeline:
    1. Ensure user exists.
    2. Get safe exercise pool.
    3. Try AI generation, fall back to rules engine.
    4. Save program + workouts + workout_exercises to DB.
    """
    # Ensure user record exists (Supabase auth creates the user, but we may
    # not have a row yet in our users table)
    user = await _ensure_user(db, user_id)

    # Deactivate any existing active program
    await _deactivate_programs(db, user_id)

    # Get safe exercises for this user
    equipment = request.available_equipment or user.available_equipment or ["bodyweight"]
    experience = request.experience_level or user.experience_level or "intermediate"

    difficulty_cap = {"beginner": 2, "intermediate": 3, "advanced": 4, "elite": 5}.get(experience, 3)

    safe_exercises = await get_safe_exercises(
        db, user_id, equipment=equipment, max_difficulty=difficulty_cap
    )

    # Get rehab exercises for active injuries
    from app.models.injury import Injury
    injury_result = await db.execute(
        select(Injury).where(Injury.user_id == user_id, Injury.is_active == True)
    )
    active_injuries = list(injury_result.scalars().all())
    injury_parts = [inj.body_part for inj in active_injuries]
    rehab_exercises = await get_rehab_exercises(db, injury_parts) if injury_parts else []

    # Build exercise name→id map
    exercise_map = {ex.name: ex.id for ex in safe_exercises + rehab_exercises}

    # Step 1: Rules engine builds template
    template = build_template_program(
        request=request,
        exercises=safe_exercises,
        rehab_exercises=rehab_exercises,
    )

    # Step 2: Try AI refinement
    ai_program = await generate_program_with_ai(
        request=request,
        safe_exercises=safe_exercises,
        rehab_exercises=rehab_exercises,
        injury_summary=[
            {"body_part": inj.body_part, "severity": inj.severity}
            for inj in active_injuries
        ],
    )

    # Use AI result if available, otherwise use template
    program_data = ai_program if ai_program else template

    # Step 3: Save to database
    program = Program(
        user_id=user_id,
        name=program_data["name"],
        goal=request.goal,
        length_weeks=request.length_weeks,
        days_per_week=request.days_per_week,
        weekly_split=program_data.get("weekly_split", {}),
        is_active=True,
    )
    db.add(program)
    await db.flush()

    # Create workouts and workout_exercises
    for week_data in program_data.get("weeks", []):
        for workout_data in week_data.get("workouts", []):
            workout = Workout(
                program_id=program.id,
                week_number=week_data["week_number"],
                day_number=workout_data["day_number"],
                name=workout_data["name"],
                estimated_duration_minutes=request.session_duration_minutes,
            )
            db.add(workout)
            await db.flush()

            for idx, ex_data in enumerate(workout_data.get("exercises", [])):
                ex_name = ex_data.get("exercise_name", "")
                ex_id = exercise_map.get(ex_name)
                if not ex_id:
                    # Try fuzzy match: look for partial name match
                    for name, eid in exercise_map.items():
                        if ex_name.lower() in name.lower() or name.lower() in ex_name.lower():
                            ex_id = eid
                            break
                if not ex_id:
                    continue  # Skip exercises we can't match

                we = WorkoutExercise(
                    workout_id=workout.id,
                    exercise_id=ex_id,
                    sets=ex_data.get("sets", 3),
                    reps=ex_data.get("reps", "8-12"),
                    rest_seconds=ex_data.get("rest_seconds", 90),
                    order=idx,
                )
                db.add(we)

    await db.flush()
    return program


async def get_daily_workout(
    db: AsyncSession,
    user_id: str,
) -> Optional[Workout]:
    """
    Get today's workout from the user's active program.
    Returns the first incomplete workout in the current week.
    """
    # Find active program
    result = await db.execute(
        select(Program).where(Program.user_id == user_id, Program.is_active == True)
    )
    program = result.scalar_one_or_none()
    if not program:
        return None

    # Find the first incomplete workout in the current week
    from sqlalchemy.orm import selectinload
    result = await db.execute(
        select(Workout)
        .options(selectinload(Workout.workout_exercises))
        .where(
            Workout.program_id == program.id,
            Workout.week_number == program.current_week,
            Workout.is_completed == False,
        )
        .order_by(Workout.day_number)
        .limit(1)
    )
    return result.scalar_one_or_none()


async def _ensure_user(db: AsyncSession, user_id: str) -> User:
    """Get or create a user record. Supabase handles real auth."""
    user = await db.get(User, user_id)
    if not user:
        user = User(id=user_id, email=f"{user_id}@placeholder.local")
        db.add(user)
        await db.flush()
    return user


async def _deactivate_programs(db: AsyncSession, user_id: str) -> None:
    result = await db.execute(
        select(Program).where(Program.user_id == user_id, Program.is_active == True)
    )
    for prog in result.scalars().all():
        prog.is_active = False
