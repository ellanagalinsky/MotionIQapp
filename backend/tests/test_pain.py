"""Tests for POST /report-pain endpoint."""

import pytest
from httpx import AsyncClient


@pytest.mark.asyncio
async def test_report_pain_creates_injury(
    client: AsyncClient, auth_headers: dict, seeded_db
):
    response = await client.post(
        "/api/v1/pain/report-pain",
        json={
            "body_part": "lower_back",
            "side": "center",
            "severity": "moderate",
            "notes": "Sharp pain during deadlifts",
        },
        headers=auth_headers,
    )
    assert response.status_code == 200
    data = response.json()
    assert data["injury_id"]
    assert "lower back" in data["message"].lower()


@pytest.mark.asyncio
async def test_report_pain_duplicate_updates(
    client: AsyncClient, auth_headers: dict, seeded_db
):
    """Reporting pain on the same body_part+side should update, not duplicate."""
    # First report
    r1 = await client.post(
        "/api/v1/pain/report-pain",
        json={"body_part": "knee_left", "severity": "mild"},
        headers=auth_headers,
    )
    assert r1.status_code == 200
    id1 = r1.json()["injury_id"]

    # Second report, same body_part
    r2 = await client.post(
        "/api/v1/pain/report-pain",
        json={"body_part": "knee_left", "severity": "severe"},
        headers=auth_headers,
    )
    assert r2.status_code == 200
    id2 = r2.json()["injury_id"]

    # Should be the same injury record, updated
    assert id1 == id2
