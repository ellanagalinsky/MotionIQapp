"""
POST /report-pain — user reports new pain from the body diagram.
"""

from fastapi import APIRouter

from app.dependencies import DBSession, CurrentUserId
from app.schemas.pain import PainReportRequest, PainReportResponse
from app.services.pain_service import report_pain

router = APIRouter()


@router.post("/report-pain", response_model=PainReportResponse)
async def report_new_pain(
    data: PainReportRequest,
    db: DBSession,
    user_id: CurrentUserId,
):
    """
    Report pain from a body diagram tap.
    Creates/updates an injury record and checks if the user's active
    program has exercises that are now contraindicated.
    """
    return await report_pain(db, user_id, data)
