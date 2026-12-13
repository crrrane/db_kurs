from fastapi import FastAPI
from sqlalchemy.exc import IntegrityError

from app.api.routes.appointments import router as appointments_router
from app.api.routes.doctors import router as doctors_router
from app.api.routes.patients import router as patients_router
from app.api.routes.payments import router as payments_router
from app.api.routes.reports import router as reports_router
from app.api.routes.slots import router as slots_router
from app.api.routes.visits import router as visits_router
from app.core.exceptions import integrity_error_handler

app = FastAPI(
    title="Clinic API",
    description="REST API информационной системы поликлиники",
    version="1.0.0",
)

app.add_exception_handler(IntegrityError, integrity_error_handler)

app.include_router(patients_router)
app.include_router(doctors_router)
app.include_router(slots_router)
app.include_router(appointments_router)
app.include_router(visits_router)
app.include_router(payments_router)
app.include_router(reports_router)


@app.get("/")
def root():
    return {"message": "Clinic API is running!"}


@app.get("/health")
def health():
    return {"status": "ok"}
