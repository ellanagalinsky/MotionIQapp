"""
Test fixtures: in-memory SQLite database, async client, seeded exercises.
"""

import pytest
import pytest_asyncio
from httpx import ASGITransport, AsyncClient
from jose import jwt
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from app.config import get_settings
from app.database import Base, get_db
from app.models import (  # noqa: F401 — registers models with Base.metadata
    User, Injury, Exercise, ExerciseContraindication,
    Program, Workout, WorkoutExercise,
)
from app.main import app

TEST_DATABASE_URL = "sqlite+aiosqlite:///./test.db"

test_engine = create_async_engine(TEST_DATABASE_URL, echo=False)
TestSessionLocal = async_sessionmaker(
    test_engine, class_=AsyncSession, expire_on_commit=False
)

TEST_USER_ID = "test-user-00000000-0000-0000-0000-000000000001"


async def override_get_db():
    async with TestSessionLocal() as session:
        try:
            yield session
            await session.commit()
        except Exception:
            await session.rollback()
            raise


app.dependency_overrides[get_db] = override_get_db


def _make_test_token(user_id: str = TEST_USER_ID) -> str:
    """Create a JWT for testing (matches the settings.jwt_secret)."""
    settings = get_settings()
    return jwt.encode(
        {"sub": user_id},
        settings.jwt_secret,
        algorithm=settings.jwt_algorithm,
    )


@pytest_asyncio.fixture(autouse=True)
async def setup_db():
    """Create tables before each test, drop after."""
    async with test_engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    yield
    async with test_engine.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)


@pytest_asyncio.fixture
async def db_session():
    async with TestSessionLocal() as session:
        yield session


@pytest_asyncio.fixture
async def client():
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as ac:
        yield ac


@pytest_asyncio.fixture
def auth_headers():
    """Authorization header with a valid test JWT."""
    token = _make_test_token()
    return {"Authorization": f"Bearer {token}"}


@pytest_asyncio.fixture
async def seeded_db(db_session: AsyncSession):
    """Seed a few exercises + contraindications for testing."""
    # Create test user
    user = User(id=TEST_USER_ID, email="test@motioniq.com", name="Test User")
    db_session.add(user)

    # Safe exercise (no contraindications)
    ex_safe = Exercise(
        name="Dead Bug",
        movement_type="isolation",
        primary_muscles=["core"],
        equipment_needed=["bodyweight"],
        difficulty=1,
    )
    db_session.add(ex_safe)

    # Exercise contraindicated for lower_back
    ex_deadlift = Exercise(
        name="Barbell Deadlift",
        movement_type="compound",
        primary_muscles=["back", "hamstrings", "glutes"],
        equipment_needed=["barbell"],
        difficulty=4,
    )
    db_session.add(ex_deadlift)
    await db_session.flush()

    contra = ExerciseContraindication(
        exercise_id=ex_deadlift.id,
        body_part="lower_back",
        min_severity="mild",
        reason="Heavy spinal loading",
    )
    db_session.add(contra)

    # Rehab exercise
    ex_catcow = Exercise(
        name="Cat-Cow Stretch",
        movement_type="mobility",
        primary_muscles=["core", "lower_back"],
        equipment_needed=["bodyweight"],
        difficulty=1,
        is_rehab=True,
        is_prehab=True,
    )
    db_session.add(ex_catcow)

    await db_session.commit()
    return db_session
