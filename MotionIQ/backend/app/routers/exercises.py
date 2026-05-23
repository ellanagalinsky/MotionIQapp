"""
GET /exercises — list exercises, optionally filtered by injury safety.
"""

from typing import Optional

from fastapi import APIRouter, Query

from app.dependencies import DBSession, CurrentUserId
from app.schemas.exercise import ExerciseResponse
from app.services.exercise_service import get_safe_exercises, get_all_exercises

router = APIRouter()


@router.get("/public", response_model=list[ExerciseResponse])
async def list_exercises_public(db: DBSession):
    """
    Public exercise catalog — no auth required.
    Returns all exercises for the iOS app to cache locally.
    """
    return await get_all_exercises(db)


@router.get("/", response_model=list[ExerciseResponse])
async def list_exercises(
    db: DBSession,
    user_id: CurrentUserId,
    safe_only: bool = Query(False, description="If true, filter out exercises contraindicated by user's injuries"),
    equipment: Optional[list[str]] = Query(None, description="Filter by available equipment"),
    max_difficulty: int = Query(5, ge=1, le=5),
):
    """
    List exercises. With `safe_only=true`, excludes exercises that conflict
    with the user's active injuries (via the exercise_contraindications table).
    """
    if safe_only:
        return await get_safe_exercises(
            db, user_id, equipment=equipment, max_difficulty=max_difficulty
        )
    return await get_all_exercises(db)
