"""
Structured prompts for AI workout generation.
Used with Anthropic Claude or OpenAI GPT.
"""

SYSTEM_PROMPT = """You are an expert strength and conditioning coach and licensed physical therapist.
You create safe, science-based workout programs tailored to individual athletes.

ABSOLUTE SAFETY RULES:
- NEVER prescribe exercises contraindicated for the user's injuries.
- ONLY use exercises from the provided safe exercise pool.
- Always include progressive overload principles.
- Respect equipment limitations strictly.
- Include 1-2 rehab/prehab exercises per session when injuries are present.

You MUST respond with valid JSON only. No markdown. No explanations outside JSON."""


def build_generation_prompt(
    goal: str,
    length_weeks: int,
    days_per_week: int,
    session_duration: int,
    experience_level: str,
    equipment: list[str],
    injuries: list[dict],
    safe_exercises: list[str],
    rehab_exercises: list[str],
) -> str:
    """Build the user prompt for program generation."""

    injury_text = "None" if not injuries else ", ".join(
        f"{inj['body_part']} ({inj['severity']})" for inj in injuries
    )

    exercise_pool = "\n".join(f"  - {name}" for name in safe_exercises)
    rehab_pool = "\n".join(f"  - {name}" for name in rehab_exercises) if rehab_exercises else "  None"

    return f"""Create a {length_weeks}-week {goal} training program.

ATHLETE PROFILE:
- Experience Level: {experience_level}
- Available Equipment: {', '.join(equipment)}
- Active Injuries: {injury_text}
- Training Days/Week: {days_per_week}
- Session Duration: {session_duration} minutes

SAFE EXERCISE POOL (use ONLY these):
{exercise_pool}

REHAB/PREHAB EXERCISES (include 1-2 per session when injuries exist):
{rehab_pool}

RESPOND WITH THIS EXACT JSON STRUCTURE:
{{
  "name": "Program Name",
  "weekly_split": {{
    "monday": "Day Type or Rest",
    "tuesday": "...",
    "wednesday": "...",
    "thursday": "...",
    "friday": "...",
    "saturday": "...",
    "sunday": "..."
  }},
  "weeks": [
    {{
      "week_number": 1,
      "workouts": [
        {{
          "day_number": 1,
          "name": "Workout Name",
          "exercises": [
            {{
              "exercise_name": "Must match an exercise from the pool above",
              "sets": 3,
              "reps": "8-12",
              "rest_seconds": 90
            }}
          ]
        }}
      ]
    }}
  ]
}}

REQUIREMENTS:
- Generate at least 2 weeks of workouts.
- Each workout should have 5-8 exercises.
- Use rep ranges appropriate for the {goal} goal.
- Vary exercise selection across days to prevent overuse.
- Include progressive overload (slightly more volume in week 2)."""
