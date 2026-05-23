from datetime import datetime
from typing import Optional

from pydantic import BaseModel, Field


class ProgramGenerateRequest(BaseModel):
    """POST /generate-program body."""
    goal: str = Field(..., description="strength | hypertrophy | endurance | weight_loss | mobility | rehabilitation")
    length_weeks: int = Field(8, ge=4, le=16, description="4, 8, 12, or 16")
    days_per_week: int = Field(4, ge=2, le=6)
    session_duration_minutes: int = Field(45, ge=20, le=120)
    available_equipment: list[str] = Field(default_factory=lambda: ["bodyweight"])
    experience_level: Optional[str] = None


class WorkoutExerciseResponse(BaseModel):
    exercise_id: str
    exercise_name: str
    sets: int
    reps: str
    rest_seconds: int
    order: int

    model_config = {"from_attributes": True}


class WorkoutResponse(BaseModel):
    id: str
    week_number: int
    day_number: int
    name: str
    estimated_duration_minutes: int
    is_completed: bool
    exercises: list[WorkoutExerciseResponse] = []

    model_config = {"from_attributes": True}


class ProgramResponse(BaseModel):
    id: str
    name: str
    goal: str
    length_weeks: int
    days_per_week: int
    weekly_split: dict
    current_week: int
    is_active: bool
    created_at: datetime
    workouts: list[WorkoutResponse] = []

    model_config = {"from_attributes": True}


class ProgramSummaryResponse(BaseModel):
    """Lightweight response without nested workouts."""
    id: str
    name: str
    goal: str
    length_weeks: int
    days_per_week: int
    current_week: int
    is_active: bool
    created_at: datetime

    model_config = {"from_attributes": True}
