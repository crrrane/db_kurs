from fastapi import APIRouter, Depends
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.core.database import get_db

router = APIRouter(prefix="/_probe", tags=["_probe"])


@router.get("/unique")
def test_unique(db: Session = Depends(get_db)):
    db.execute(text(
        "INSERT INTO patients (card_number, full_name, birth_date, phone) "
        "VALUES ('ПК-00001', 'Дубль', '1990-01-01', '+70000000000')"
    ))
    db.commit()
    return {"ok": True}


@router.get("/fk")
def test_fk(db: Session = Depends(get_db)):
    db.execute(text(
        "INSERT INTO appointments (patient_id, doctor_id, starts_at) "
        "VALUES (999999999, 1, now() + interval '1 day')"
    ))
    db.commit()
    return {"ok": True}


@router.get("/check")
def test_check(db: Session = Depends(get_db)):
    db.execute(text(
        "INSERT INTO patients (card_number, full_name, birth_date, phone) "
        "VALUES ('ПК-TEST-ERR', 'Тест', '1990-01-01', '12345')"
    ))
    db.commit()
    return {"ok": True}


@router.get("/trigger")
def test_trigger(db: Session = Depends(get_db)):
    db.execute(text(
        "INSERT INTO payments (visit_id, amount, method, paid_at) "
        "SELECT v.visit_id, 1.00, 'карта', now() "
        "FROM visits v "
        "JOIN visit_services vs ON vs.visit_id = v.visit_id "
        "WHERE NOT EXISTS (SELECT 1 FROM payments p WHERE p.visit_id = v.visit_id) "
        "LIMIT 1"
    ))
    db.commit()
    return {"ok": True}
