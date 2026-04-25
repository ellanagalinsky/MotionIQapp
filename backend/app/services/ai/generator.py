"""
AI Workout Generator — sends structured prompts to LLMs and validates responses.

Supports Anthropic Claude (primary) and OpenAI (fallback).
Always validates the JSON output before returning it.
"""

import json
import logging
from typing import Optional

from pydantic import BaseModel, ValidationError

from app.config import get_settings
from app.models.exercise import Exercise
from app.schemas.program import ProgramGenerateRequest
from app.services.ai.prompts import SYSTEM_PROMPT, build_generation_prompt

logger = logging.getLogger(__name__)


# ---------- Response validation schema ----------

class AIExercise(BaseModel):
    exercise_name: str
    sets: int
    reps: str
    rest_seconds: int


class AIWorkout(BaseModel):
    day_number: int
    name: str
    exercises: list[AIExercise]


class AIWeek(BaseModel):
    week_number: int
    workouts: list[AIWorkout]


class AIProgramResponse(BaseModel):
    """Validates the JSON shape returned by the LLM."""
    name: str
    weekly_split: dict[str, str]
    weeks: list[AIWeek]


# ---------- Main generator ----------

async def generate_program_with_ai(
    request: ProgramGenerateRequest,
    safe_exercises: list[Exercise],
    rehab_exercises: list[Exercise],
    injury_summary: list[dict],
) -> Optional[dict]:
    """
    Try AI generation. Returns validated dict or None if unavailable/failed.
    """
    settings = get_settings()

    prompt = build_generation_prompt(
        goal=request.goal,
        length_weeks=request.length_weeks,
        days_per_week=request.days_per_week,
        session_duration=request.session_duration_minutes,
        experience_level=request.experience_level or "intermediate",
        equipment=request.available_equipment,
        injuries=injury_summary,
        safe_exercises=[e.name for e in safe_exercises],
        rehab_exercises=[e.name for e in rehab_exercises],
    )

    raw_json: Optional[str] = None

    # Try primary provider
    if settings.ai_provider == "anthropic" and settings.anthropic_api_key:
        raw_json = await _call_anthropic(prompt, settings.anthropic_api_key)
    elif settings.ai_provider == "openai" and settings.openai_api_key:
        raw_json = await _call_openai(prompt, settings.openai_api_key)

    # Fallback to the other provider
    if raw_json is None and settings.openai_api_key:
        raw_json = await _call_openai(prompt, settings.openai_api_key)
    if raw_json is None and settings.anthropic_api_key:
        raw_json = await _call_anthropic(prompt, settings.anthropic_api_key)

    if raw_json is None:
        logger.info("No AI provider available, falling back to rules engine")
        return None

    # Validate response
    return _validate_response(raw_json)


# ---------- Provider implementations ----------

async def _call_anthropic(prompt: str, api_key: str) -> Optional[str]:
    """Call Anthropic Claude API."""
    try:
        import anthropic

        client = anthropic.AsyncAnthropic(api_key=api_key)
        message = await client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=4096,
            system=SYSTEM_PROMPT,
            messages=[{"role": "user", "content": prompt}],
        )
        return message.content[0].text
    except Exception as e:
        logger.warning(f"Anthropic call failed: {e}")
        return None


async def _call_openai(prompt: str, api_key: str) -> Optional[str]:
    """Call OpenAI API."""
    try:
        import openai

        client = openai.AsyncOpenAI(api_key=api_key)
        response = await client.chat.completions.create(
            model="gpt-4o",
            messages=[
                {"role": "system", "content": SYSTEM_PROMPT},
                {"role": "user", "content": prompt},
            ],
            max_tokens=4096,
            response_format={"type": "json_object"},
        )
        return response.choices[0].message.content
    except Exception as e:
        logger.warning(f"OpenAI call failed: {e}")
        return None


# ---------- Validation ----------

def _validate_response(raw_json: str) -> Optional[dict]:
    """
    Parse and validate the LLM's JSON response.
    Returns a validated dict or None if invalid.
    """
    try:
        data = json.loads(raw_json)
    except json.JSONDecodeError as e:
        logger.error(f"AI returned invalid JSON: {e}")
        return None

    try:
        validated = AIProgramResponse(**data)
        return validated.model_dump()
    except ValidationError as e:
        logger.error(f"AI response failed validation: {e}")
        return None
