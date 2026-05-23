"""
GET /daily-workout — returns today's workout from the active program.
"""

from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import selectinload

from app.dependencies import DBSession, CurrentUserId
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.schemas.program import WorkoutResponse, WorkoutExerciseResponse
from app.services.program_service import get_daily_workout

router = APIRouter()


@router.get("/daily-workout", response_model=Optional[WorkoutResponse])
async def daily_workout(
    db: DBSession,
    user_id: CurrentUserId,
):
    """
    Get today's workout — the next incomplete workout in the current week
    of the user's active program.
    Returns null if no active program or all workouts are done this week.
    """
    workout = await get_daily_workout(db, user_id)
    if not workout:
        return None

    # Load exercises for the workout
    result = await db.execute(
        select(WorkoutExercise)
        .options(selectinload(WorkoutExercise.exercise))
        .where(WorkoutExercise.workout_id == workout.id)
        .order_by(WorkoutExercise.order)
    )
    workout_exercises = list(result.scalars().all())

    return WorkoutResponse(
        id=workout.id,
        week_number=workout.week_number,
        day_number=workout.day_number,
        name=workout.name,
        estimated_duration_minutes=workout.estimated_duration_minutes,
        is_completed=workout.is_completed,
        exercises=[
            WorkoutExerciseResponse(
                exercise_id=we.exercise_id,
                exercise_name=we.exercise.name if we.exercise else "Unknown",
                sets=we.sets,
                reps=we.reps,
                rest_seconds=we.rest_seconds,
                order=we.order,
            )
            for we in workout_exercises
        ],
    )


@router.post("/{workout_id}/complete", response_model=dict)
async def complete_workout(
    workout_id: str,
    db: DBSession,
    user_id: CurrentUserId,
):
    """Mark a workout as completed."""
    workout = await db.get(Workout, workout_id)
    if not workout:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Workout not found")

    workout.is_completed = True
    workout.completed_at = datetime.now(timezone.utc)
    await db.flush()

    return {"message": "Workout completed", "workout_id": workout_id}
