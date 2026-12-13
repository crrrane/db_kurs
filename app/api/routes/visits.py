from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.schemas.visit import VisitCreate, VisitOut
from app.services.visit_service import create_visit

router = APIRouter(prefix="/visits", tags=["visits"])


@router.post("", response_model=VisitOut, status_code=status.HTTP_201_CREATED)
def create_visit_endpoint(
    payload: VisitCreate,
    db: Session = Depends(get_db),
):
    return create_visit(
        db,
        appointment_id=payload.appointment_id,
        complaints=payload.complaints,
        conclusion=payload.conclusion,
    )
