from typing import Optional

from pydantic import BaseModel


class ExerciseResponse(BaseModel):
    id: str
    name: str
    category: str = ""
    movement_pattern: str = ""
    movement_type: str = "compound"
    movement_tags: list[str] = []
    injury_tags: list[str] = []
    primary_muscles: list[str] = []
    secondary_muscles: list[str] = []
    equipment: list[str] = []
    difficulty: str = "Intermediate"
    unilateral: bool = False
    impact_level: str = "Low"
    spinal_load: str = "Low"
    contraindication_texts: list[str] = []
    video_url: Optional[str] = None
    is_rehab: bool = False
    is_prehab: bool = False

    model_config = {"from_attributes": True}


class ExerciseFilter(BaseModel):
    """Query parameters for filtering exercises."""
    movement_type: Optional[str] = None
    muscle_group: Optional[str] = None
    equipment: Optional[list[str]] = None
    max_difficulty: Optional[str] = None
    is_rehab: Optional[bool] = None
    is_prehab: Optional[bool] = None
