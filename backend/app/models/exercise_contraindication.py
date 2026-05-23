"""
Join table: which exercises are unsafe for which body parts at which severity.

Example row:
  exercise_id = "deadlift-uuid"
  body_part = "lower_back"
  min_severity = "moderate"
  reason = "Compressive loading on lumbar spine"

This means: if a user has a moderate or severe lower_back injury,
deadlifts should be excluded from their program.
"""

import uuid

from typing import Optional

from sqlalchemy import String, Text, ForeignKey
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base

# Severity ordering for comparison
SEVERITY_RANK = {"mild": 1, "moderate": 2, "severe": 3}


class ExerciseContraindication(Base):
    __tablename__ = "exercise_contraindications"

    id: Mapped[str] = mapped_column(
        String(36), primary_key=True, default=lambda: str(uuid.uuid4())
    )
    exercise_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("exercises.id", ondelete="CASCADE"), index=True
    )
    body_part: Mapped[str] = mapped_column(String(50), index=True)
    min_severity: Mapped[str] = mapped_column(String(10), default="mild")
    reason: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    # Relationships
    exercise = relationship("Exercise", back_populates="contraindications")
