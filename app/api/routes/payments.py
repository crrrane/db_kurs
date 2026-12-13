from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.schemas.payment import PaymentCreate, PaymentOut
from app.services.payment_service import create_payment

router = APIRouter(prefix="/payments", tags=["payments"])


@router.post("", response_model=PaymentOut, status_code=status.HTTP_201_CREATED)
def create_payment_endpoint(
    payload: PaymentCreate,
    db: Session = Depends(get_db),
):
    try:
        return create_payment(db, visit_id=payload.visit_id, method=payload.method)
    except ValueError as e:
        raise HTTPException(status_code=422, detail=str(e))
