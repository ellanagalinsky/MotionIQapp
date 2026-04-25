"""
POST /generate-program — generates a full workout program.
"""

from typing import Optional

from fastapi import APIRouter, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import selectinload

from app.dependencies import DBSession, CurrentUserId
from app.models.program import Program
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise
from app.models.exercise import Exercise
from app.schemas.program import (
    ProgramGenerateRequest,
    ProgramResponse,
    ProgramSummaryResponse,
    WorkoutResponse,
    WorkoutExerciseResponse,
)
from app.services.program_service import generate_program

router = APIRouter()


@router.post("/generate-program", response_model=ProgramSummaryResponse, status_code=201)
async def generate_new_program(
    request: ProgramGenerateRequest,
    db: DBSession,
    user_id: CurrentUserId,
):
    """
    Generate a new workout program.
    Pipeline: injury filter → rules engine → AI refinement → save.
    Deactivates any existing active program.
    """
    program = await generate_program(db, user_id, request)
    return program


@router.get("/active", response_model=Optional[ProgramResponse])
async def get_active_program(
    db: DBSession,
    user_id: CurrentUserId,
):
    """Get the user's currently active program with all workouts and exercises."""
    result = await db.execute(
        select(Program)
        .where(Program.user_id == user_id, Program.is_active == True)
        .options(
            selectinload(Program.workouts)
            .selectinload(Workout.workout_exercises)
            .selectinload(WorkoutExercise.exercise)
        )
    )
    program = result.scalar_one_or_none()
    if not program:
        return None

    # Build response with exercise names resolved
    workout_responses = []
    for w in sorted(program.workouts, key=lambda x: (x.week_number, x.day_number)):
        ex_responses = []
        for we in sorted(w.workout_exercises, key=lambda x: x.order):
            ex_responses.append(WorkoutExerciseResponse(
                exercise_id=we.exercise_id,
                exercise_name=we.exercise.name if we.exercise else "Unknown",
                sets=we.sets,
                reps=we.reps,
                rest_seconds=we.rest_seconds,
                order=we.order,
            ))
        workout_responses.append(WorkoutResponse(
            id=w.id,
            week_number=w.week_number,
            day_number=w.day_number,
            name=w.name,
            estimated_duration_minutes=w.estimated_duration_minutes,
            is_completed=w.is_completed,
            exercises=ex_responses,
        ))

    return ProgramResponse(
        id=program.id,
        name=program.name,
        goal=program.goal,
        length_weeks=program.length_weeks,
        days_per_week=program.days_per_week,
        weekly_split=program.weekly_split,
        current_week=program.current_week,
        is_active=program.is_active,
        created_at=program.created_at,
        workouts=workout_responses,
    )


@router.get("/", response_model=list[ProgramSummaryResponse])
async def list_programs(
    db: DBSession,
    user_id: CurrentUserId,
):
    """List all programs for the current user (summaries only)."""
    result = await db.execute(
        select(Program)
        .where(Program.user_id == user_id)
        .order_by(Program.created_at.desc())
    )
    return list(result.scalars().all())
