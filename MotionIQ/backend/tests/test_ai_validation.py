"""Tests for AI response validation logic."""

import pytest

from app.services.ai.generator import _validate_response


def test_valid_ai_response():
    raw = '''{
        "name": "Test Program",
        "weekly_split": {"monday": "Push", "tuesday": "Rest"},
        "weeks": [
            {
                "week_number": 1,
                "workouts": [
                    {
                        "day_number": 1,
                        "name": "Push Day",
                        "exercises": [
                            {"exercise_name": "Bench Press", "sets": 4, "reps": "8-12", "rest_seconds": 90}
                        ]
                    }
                ]
            }
        ]
    }'''
    result = _validate_response(raw)
    assert result is not None
    assert result["name"] == "Test Program"
    assert len(result["weeks"]) == 1
    assert len(result["weeks"][0]["workouts"][0]["exercises"]) == 1


def test_invalid_json():
    result = _validate_response("this is not json")
    assert result is None


def test_missing_required_fields():
    result = _validate_response('{"name": "Test"}')
    assert result is None


def test_wrong_types():
    raw = '''{
        "name": "Test",
        "weekly_split": "not a dict",
        "weeks": "not a list"
    }'''
    result = _validate_response(raw)
    assert result is None
