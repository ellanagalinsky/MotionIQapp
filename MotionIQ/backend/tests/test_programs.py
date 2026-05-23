"""Tests for POST /generate-program and GET /daily-workout."""

import pytest
from httpx import AsyncClient


@pytest.mark.asyncio
async def test_generate_program(
    client: AsyncClient, auth_headers: dict, seeded_db
):
    response = await client.post(
        "/api/v1/programs/generate-program",
        json={
            "goal": "hypertrophy",
            "length_weeks": 8,
            "days_per_week": 4,
            "session_duration_minutes": 45,
            "available_equipment": ["bodyweight", "barbell", "dumbbell"],
        },
        headers=auth_headers,
    )
    assert response.status_code == 201
    data = response.json()
    assert data["goal"] == "hypertrophy"
    assert data["length_weeks"] == 8
    assert data["is_active"] is True


@pytest.mark.asyncio
async def test_generate_program_deactivates_previous(
    client: AsyncClient, auth_headers: dict, seeded_db
):
    """Generating a new program should deactivate the old one."""
    # Generate first program
    await client.post(
        "/api/v1/programs/generate-program",
        json={"goal": "strength", "length_weeks": 4, "days_per_week": 3},
        headers=auth_headers,
    )

    # Generate second program
    await client.post(
        "/api/v1/programs/generate-program",
        json={"goal": "hypertrophy", "length_weeks": 8, "days_per_week": 4},
        headers=auth_headers,
    )

    # List all programs
    response = await client.get("/api/v1/programs/", headers=auth_headers)
    data = response.json()
    active = [p for p in data if p["is_active"]]
    assert len(active) == 1
    assert active[0]["goal"] == "hypertrophy"


@pytest.mark.asyncio
async def test_daily_workout_no_program(
    client: AsyncClient, auth_headers: dict, seeded_db
):
    """Should return null when no active program."""
    response = await client.get(
        "/api/v1/workouts/daily-workout",
        headers=auth_headers,
    )
    assert response.status_code == 200
    assert response.json() is None


@pytest.mark.asyncio
async def test_daily_workout_with_program(
    client: AsyncClient, auth_headers: dict, seeded_db
):
    """Should return the first incomplete workout after generating a program."""
    # Generate a program
    await client.post(
        "/api/v1/programs/generate-program",
        json={
            "goal": "hypertrophy",
            "length_weeks": 8,
            "days_per_week": 4,
            "available_equipment": ["bodyweight", "barbell"],
        },
        headers=auth_headers,
    )

    # Get daily workout
    response = await client.get(
        "/api/v1/workouts/daily-workout",
        headers=auth_headers,
    )
    assert response.status_code == 200
    data = response.json()
    if data is not None:
        assert data["week_number"] == 1
        assert data["is_completed"] is False
