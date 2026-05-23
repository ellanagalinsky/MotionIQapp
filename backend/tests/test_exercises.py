"""Tests for GET /exercises endpoint and exercise filtering logic."""

import pytest
from httpx import AsyncClient
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.injury import Injury
from tests.conftest import TEST_USER_ID


@pytest.mark.asyncio
async def test_list_all_exercises(client: AsyncClient, auth_headers: dict, seeded_db):
    response = await client.get("/api/v1/exercises/", headers=auth_headers)
    assert response.status_code == 200
    data = response.json()
    assert len(data) == 3  # Dead Bug, Deadlift, Cat-Cow
    names = {ex["name"] for ex in data}
    assert "Dead Bug" in names
    assert "Barbell Deadlift" in names


@pytest.mark.asyncio
async def test_safe_exercises_filters_contraindicated(
    client: AsyncClient, auth_headers: dict, seeded_db: AsyncSession
):
    """User with lower_back injury should NOT see Deadlift in safe exercises."""
    # Add a lower_back injury
    injury = Injury(
        user_id=TEST_USER_ID,
        body_part="lower_back",
        severity="moderate",
    )
    seeded_db.add(injury)
    await seeded_db.commit()

    response = await client.get(
        "/api/v1/exercises/",
        params={"safe_only": True},
        headers=auth_headers,
    )
    assert response.status_code == 200
    data = response.json()
    names = {ex["name"] for ex in data}
    assert "Barbell Deadlift" not in names
    assert "Dead Bug" in names


@pytest.mark.asyncio
async def test_safe_exercises_no_injuries(
    client: AsyncClient, auth_headers: dict, seeded_db
):
    """User with no injuries should see all exercises (within equipment/difficulty)."""
    response = await client.get(
        "/api/v1/exercises/",
        params={"safe_only": True},
        headers=auth_headers,
    )
    assert response.status_code == 200
    data = response.json()
    assert len(data) == 3
