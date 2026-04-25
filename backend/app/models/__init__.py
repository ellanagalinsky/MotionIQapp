# Import all models so Base.metadata discovers every table
from app.models.user import User
from app.models.injury import Injury
from app.models.exercise import Exercise
from app.models.exercise_contraindication import ExerciseContraindication
from app.models.program import Program
from app.models.workout import Workout
from app.models.workout_exercise import WorkoutExercise

__all__ = [
    "User",
    "Injury",
    "Exercise",
    "ExerciseContraindication",
    "Program",
    "Workout",
    "WorkoutExercise",
]
