"""
Application configuration loaded from environment variables.
Uses pydantic-settings for validation and type coercion.
"""

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
    )

    # Supabase
    supabase_url: str = ""
    supabase_key: str = ""  # anon key (for client-facing)
    supabase_service_key: str = ""  # service role key (for server-side)
    database_url: str = "postgresql+asyncpg://postgres:password@localhost:5432/motioniq"

    # Auth — Supabase JWT verification
    jwt_secret: str = "super-secret-jwt-token-for-dev"
    jwt_algorithm: str = "HS256"

    # AI
    anthropic_api_key: str = ""
    openai_api_key: str = ""
    ai_provider: str = "anthropic"  # "anthropic" or "openai"

    # App
    app_env: str = "development"
    debug: bool = True
    cors_origins: list[str] = ["http://localhost:3000"]

    @property
    def is_production(self) -> bool:
        return self.app_env == "production"


@lru_cache
def get_settings() -> Settings:
    return Settings()
