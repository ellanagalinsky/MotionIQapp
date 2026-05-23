"""
FastAPI application entry point.
"""

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import get_settings
from app.database import create_tables
from app.middleware.error_handler import register_error_handlers
from app.routers import exercises, programs, workouts, pain


@asynccontextmanager
async def lifespan(application: FastAPI):
    """Startup/shutdown lifecycle events."""
    # Tables are created by the seed script (scripts/seed_exercises.py).
    # SQLAlchemy's create_tables() doesn't work with Supabase's transaction pooler.
    yield


app = FastAPI(
    title="MotionIQ API",
    description="Adaptive fitness programming that works around your injuries.",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS
settings = get_settings()
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Error handlers
register_error_handlers(app)

# Routers
app.include_router(exercises.router, prefix="/api/v1/exercises", tags=["exercises"])
app.include_router(programs.router, prefix="/api/v1/programs", tags=["programs"])
app.include_router(workouts.router, prefix="/api/v1/workouts", tags=["workouts"])
app.include_router(pain.router, prefix="/api/v1/pain", tags=["pain"])


@app.get("/health")
async def health_check():
    return {"status": "healthy", "version": "1.0.0"}
