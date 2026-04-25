import uuid
from datetime import datetime, timezone

from typing import Optional

from sqlalchemy import String, Boolean, Text, DateTime, JSON
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


class Exercise(Base):
    __tablename__ = "exercises"

    id: Mapped[str] = mapped_column(
        String(36), primary_key=True, default=lambda: str(uuid.uuid4())
    )
    name: Mapped[str] = mapped_column(String(200), unique=True, index=True)
    category: Mapped[str] = mapped_column(String(50), default="")
    movement_pattern: Mapped[str] = mapped_column(String(50), default="")
    movement_type: Mapped[str] = mapped_column(String(20), default="compound")
    movement_tags: Mapped[list] = mapped_column(JSON, default=list)
    injury_tags: Mapped[list] = mapped_column(JSON, default=list)
    primary_muscles: Mapped[list] = mapped_column(JSON, default=list)
    secondary_muscles: Mapped[list] = mapped_column(JSON, default=list)
    equipment: Mapped[list] = mapped_column(JSON, default=list)
    difficulty: Mapped[str] = mapped_column(String(20), default="Intermediate")
    unilateral: Mapped[bool] = mapped_column(Boolean, default=False)
    impact_level: Mapped[str] = mapped_column(String(20), default="Low")
    spinal_load: Mapped[str] = mapped_column(String(20), default="Low")
    contraindication_texts: Mapped[list] = mapped_column(JSON, default=list)
    video_url: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)
    is_rehab: Mapped[bool] = mapped_column(Boolean, default=False)
    is_prehab: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=lambda: datetime.now(timezone.utc)
    )

    # Relationships
    contraindications = relationship(
        "ExerciseContraindication", back_populates="exercise", cascade="all, delete-orphan"
    )
    workout_exercises = relationship(
        "WorkoutExercise", back_populates="exercise"
    )
