"""
Shared FastAPI dependencies injected into route handlers.
"""

from typing import Annotated

from fastapi import Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.database import get_db
from app.config import Settings, get_settings
from app.middleware.auth import get_current_user_id

DBSession = Annotated[AsyncSession, Depends(get_db)]
AppSettings = Annotated[Settings, Depends(get_settings)]
CurrentUserId = Annotated[str, Depends(get_current_user_id)]
