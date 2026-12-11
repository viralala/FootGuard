"""FootGuard 360 AI backend. Run: uvicorn app.main:app --reload  (docs at /docs)"""

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from .config import get_settings
from .db import engine, init_db
from .models import User
from .routers import auth, demo, doctor, ivr, ml, patient, readings


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_db()
    s = get_settings()
    if s.seed_on_startup:
        with Session(engine) as db:
            empty = (db.scalar(select(func.count(User.id))) or 0) == 0
        if empty:
            from .simulator.seed import seed

            seed()
    yield


settings = get_settings()
app = FastAPI(
    title=f"{settings.app_name} API",
    version="0.1.0",
    description="Diabetic-foot monitoring backend: insole ingestion, clinical rules, personal-baseline ML, "
                "bilingual recommendations. Screening and escalation only; not a diagnostic device.",
    lifespan=lifespan,
)
app.add_middleware(CORSMiddleware, allow_origins=[o.strip() for o in settings.cors_origins.split(",")],
                   allow_methods=["*"], allow_headers=["*"])


@app.middleware("http")
async def data_mode_header(request, call_next):
    response = await call_next(request)
    response.headers["X-Data-Mode"] = "demo-simulated" if settings.demo_mode else "real"
    return response


for r in (auth.router, patient.router, readings.router, doctor.router, ml.router, ivr.router, demo.router):
    app.include_router(r)


@app.get("/api/health")
def health():
    return {"ok": True, "app": settings.app_name, "demo_mode": settings.demo_mode}
