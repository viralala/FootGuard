"""Database tables. Mirrors the PRD 'Core data' list plus the ML tables from the build prompt."""

from datetime import date, datetime

from sqlalchemy import JSON, Boolean, Date, DateTime, Float, ForeignKey, Integer, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .db import Base


def _now() -> datetime:
    return datetime.now()


class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(primary_key=True)
    role: Mapped[str] = mapped_column(String(16))  # patient | doctor | staff | admin
    name: Mapped[str] = mapped_column(String(120))
    phone: Mapped[str] = mapped_column(String(20), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    language: Mapped[str] = mapped_column(String(2), default="en")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class Patient(Base):
    __tablename__ = "patients"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), unique=True)
    doctor_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    age: Mapped[int | None] = mapped_column(Integer, nullable=True)
    sex: Mapped[str | None] = mapped_column(String(8), nullable=True)
    diabetes_type: Mapped[str] = mapped_column(String(8), default="T2")
    years_since_diagnosis: Mapped[int | None] = mapped_column(Integer, nullable=True)
    past_ulcer: Mapped[bool] = mapped_column(Boolean, default=False)
    past_amputation: Mapped[bool] = mapped_column(Boolean, default=False)
    neuropathy_known: Mapped[bool] = mapped_column(Boolean, default=False)
    risk_group: Mapped[int] = mapped_column(Integer, default=0)  # IWGDF 0-3
    shoe_size: Mapped[str | None] = mapped_column(String(8), nullable=True)
    medicines: Mapped[list] = mapped_column(JSON, default=list)
    emergency_contact: Mapped[str | None] = mapped_column(String(40), nullable=True)
    caregiver_name: Mapped[str | None] = mapped_column(String(120), nullable=True)
    caregiver_phone: Mapped[str | None] = mapped_column(String(20), nullable=True)
    caregiver_consent: Mapped[bool] = mapped_column(Boolean, default=False)
    consent_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    city: Mapped[str | None] = mapped_column(String(60), nullable=True)
    persona: Mapped[str | None] = mapped_column(String(40), nullable=True)  # synthetic scenario name (demo only)

    user: Mapped[User] = relationship(foreign_keys=[user_id])
    doctor: Mapped[User | None] = relationship(foreign_keys=[doctor_id])
    care_plan: Mapped["CarePlan"] = relationship(back_populates="patient", uselist=False)


class CarePlan(Base):
    __tablename__ = "care_plans"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), unique=True)
    glucose_low: Mapped[float] = mapped_column(Float, default=70)
    glucose_high: Mapped[float] = mapped_column(Float, default=180)
    glucose_very_high: Mapped[float] = mapped_column(Float, default=300)
    pressure_limit_kpa: Mapped[float] = mapped_column(Float, default=450)
    wear_target_hours: Mapped[float] = mapped_column(Float, default=6)
    delta_t_threshold_c: Mapped[float] = mapped_column(Float, default=2.2)
    massage_enabled: Mapped[bool] = mapped_column(Boolean, default=False)  # doctor must switch on (PRD §9)
    massage_minutes: Mapped[int] = mapped_column(Integer, default=30)
    leg_raise_enabled: Mapped[bool] = mapped_column(Boolean, default=False)
    leg_raise_minutes: Mapped[int] = mapped_column(Integer, default=15)
    touch_test_every_days: Mapped[int] = mapped_column(Integer, default=30)
    follow_up_instructions: Mapped[str | None] = mapped_column(Text, nullable=True)
    updated_by: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=_now, onupdate=_now)

    patient: Mapped[Patient] = relationship(back_populates="care_plan")


class Device(Base):
    __tablename__ = "devices"
    __table_args__ = (UniqueConstraint("patient_id", "shoe"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    shoe: Mapped[str] = mapped_column(String(1))  # L | R
    device_id: Mapped[str] = mapped_column(String(40))
    firmware: Mapped[str] = mapped_column(String(20), default="sim-0.1")
    transport: Mapped[str] = mapped_column(String(12), default="simulated")  # ble | serial | http | simulated
    battery_pct: Mapped[float | None] = mapped_column(Float, nullable=True)
    last_sync: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)


class InsoleReading(Base):
    __tablename__ = "insole_readings"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    shoe: Mapped[str] = mapped_column(String(1))
    ts: Mapped[datetime] = mapped_column(DateTime, index=True)
    p_hallux: Mapped[float | None] = mapped_column(Float, nullable=True)
    p_met1: Mapped[float | None] = mapped_column(Float, nullable=True)
    p_met3: Mapped[float | None] = mapped_column(Float, nullable=True)
    p_met5: Mapped[float | None] = mapped_column(Float, nullable=True)
    p_midfoot: Mapped[float | None] = mapped_column(Float, nullable=True)
    p_heel: Mapped[float | None] = mapped_column(Float, nullable=True)
    t_hallux: Mapped[float | None] = mapped_column(Float, nullable=True)
    t_met1: Mapped[float | None] = mapped_column(Float, nullable=True)
    t_heel: Mapped[float | None] = mapped_column(Float, nullable=True)
    humidity: Mapped[float | None] = mapped_column(Float, nullable=True)
    steps: Mapped[int] = mapped_column(Integer, default=0)
    interval_s: Mapped[int] = mapped_column(Integer, default=60)  # how many seconds this frame summarises
    battery_pct: Mapped[float | None] = mapped_column(Float, nullable=True)
    source: Mapped[str] = mapped_column(String(10), default="simulated")  # live | simulated


class DailyFootSummary(Base):
    __tablename__ = "daily_foot_summary"
    __table_args__ = (UniqueConstraint("patient_id", "day"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    day: Mapped[date] = mapped_column(Date, index=True)
    features: Mapped[dict] = mapped_column(JSON)  # every engineered feature (see ml/features.py)
    max_abs_delta_t: Mapped[float | None] = mapped_column(Float, nullable=True)
    hottest_site: Mapped[str | None] = mapped_column(String(12), nullable=True)
    hottest_foot: Mapped[str | None] = mapped_column(String(1), nullable=True)
    peak_pressure_kpa: Mapped[float | None] = mapped_column(Float, nullable=True)
    peak_pressure_site: Mapped[str | None] = mapped_column(String(12), nullable=True)
    peak_pressure_foot: Mapped[str | None] = mapped_column(String(1), nullable=True)
    steps: Mapped[int] = mapped_column(Integer, default=0)
    wear_minutes: Mapped[int] = mapped_column(Integer, default=0)
    live_fraction: Mapped[float] = mapped_column(Float, default=0.0)
    scenario_label: Mapped[int | None] = mapped_column(Integer, nullable=True)  # synthetic ground truth, demo only


class GlucoseReading(Base):
    __tablename__ = "glucose_readings"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    taken_on: Mapped[date] = mapped_column(Date)
    place: Mapped[str] = mapped_column(String(20), default="home")  # home | lab | clinic | hospital
    region: Mapped[str | None] = mapped_column(String(60), nullable=True)
    test_type: Mapped[str] = mapped_column(String(10))  # fasting | pp | random | hba1c
    value: Mapped[float] = mapped_column(Float)
    unit: Mapped[str] = mapped_column(String(6))  # mg/dL | %
    photo_url: Mapped[str | None] = mapped_column(String(255), nullable=True)
    source: Mapped[str] = mapped_column(String(10), default="manual")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class Checkin(Base):
    __tablename__ = "checkins"
    __table_args__ = (UniqueConstraint("patient_id", "day"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    day: Mapped[date] = mapped_column(Date)
    burning: Mapped[bool] = mapped_column(Boolean, default=False)
    redness: Mapped[bool] = mapped_column(Boolean, default=False)
    wound: Mapped[bool] = mapped_column(Boolean, default=False)
    discomfort: Mapped[bool] = mapped_column(Boolean, default=False)
    wore_insole: Mapped[bool] = mapped_column(Boolean, default=True)
    discharge: Mapped[bool] = mapped_column(Boolean, default=False)
    fever: Mapped[bool] = mapped_column(Boolean, default=False)
    numbness_score: Mapped[int | None] = mapped_column(Integer, nullable=True)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class TouchTest(Base):
    __tablename__ = "touch_tests"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    day: Mapped[date] = mapped_column(Date)
    answers: Mapped[dict] = mapped_column(JSON)  # {"L_hallux": true, "L_toe3": ..., "R_toe5": ...}
    not_felt: Mapped[int] = mapped_column(Integer)
    numbness_score: Mapped[int | None] = mapped_column(Integer, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class Assessment(Base):
    """Daily monitoring output: rules + ML + symptoms merged. What both apps display."""

    __tablename__ = "assessments"
    __table_args__ = (UniqueConstraint("patient_id", "day"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    day: Mapped[date] = mapped_column(Date, index=True)
    status: Mapped[str] = mapped_column(String(20))  # urgent | review | watch | no_change | insufficient_data
    anomaly_score: Mapped[float | None] = mapped_column(Float, nullable=True)
    is_anomaly: Mapped[bool] = mapped_column(Boolean, default=False)
    model_version: Mapped[str | None] = mapped_column(String(40), nullable=True)
    contributions: Mapped[list] = mapped_column(JSON, default=list)
    rule_hits: Mapped[list] = mapped_column(JSON, default=list)
    recommendations: Mapped[list] = mapped_column(JSON, default=list)
    data_quality: Mapped[dict] = mapped_column(JSON, default=dict)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now, onupdate=_now)


class Alert(Base):
    __tablename__ = "alerts"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    rule: Mapped[str] = mapped_column(String(40))
    severity: Mapped[str] = mapped_column(String(10))  # urgent | high | medium | low
    day: Mapped[date] = mapped_column(Date)
    value: Mapped[float | None] = mapped_column(Float, nullable=True)
    message: Mapped[str] = mapped_column(Text)
    details: Mapped[dict] = mapped_column(JSON, default=dict)
    status: Mapped[str] = mapped_column(String(14), default="open")  # open | acknowledged | closed
    assigned_to: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)
    acknowledged_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    closed_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)


class Appointment(Base):
    __tablename__ = "appointments"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    doctor_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    starts_at: Mapped[datetime] = mapped_column(DateTime)
    kind: Mapped[str] = mapped_column(String(10), default="in_person")  # in_person | video
    status: Mapped[str] = mapped_column(String(12), default="requested")  # requested | booked | done | cancelled | no_show
    created_by: Mapped[str] = mapped_column(String(14), default="patient")  # patient | auto_referral | staff
    reason: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class Message(Base):
    __tablename__ = "messages"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    sender_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)  # null = AI / system
    lane: Mapped[str] = mapped_column(String(6))  # ai | human | system
    text: Mapped[str] = mapped_column(Text)
    language: Mapped[str] = mapped_column(String(2), default="en")
    red_flag: Mapped[bool] = mapped_column(Boolean, default=False)
    kb_id: Mapped[str | None] = mapped_column(String(40), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class ClinicalNote(Base):
    __tablename__ = "clinical_notes"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    doctor_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    text: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class IVRCall(Base):
    __tablename__ = "ivr_calls"
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    language: Mapped[str] = mapped_column(String(2), default="hi")
    reason: Mapped[str] = mapped_column(String(40))
    answers: Mapped[dict] = mapped_column(JSON, default=dict)
    attempts: Mapped[int] = mapped_column(Integer, default=1)
    outcome: Mapped[str] = mapped_column(String(20), default="pending")  # ok | needs_human | no_answer | pending
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class MLModel(Base):
    __tablename__ = "ml_models"
    id: Mapped[int] = mapped_column(primary_key=True)
    version: Mapped[str] = mapped_column(String(40), unique=True)
    kind: Mapped[str] = mapped_column(String(20))  # isolation_forest | random_forest | xgboost
    task: Mapped[str] = mapped_column(String(12))  # anomaly | classify
    path: Mapped[str] = mapped_column(String(255))
    dataset_name: Mapped[str] = mapped_column(String(120))
    is_synthetic: Mapped[bool] = mapped_column(Boolean, default=True)
    feature_cols: Mapped[list] = mapped_column(JSON)
    metrics: Mapped[dict] = mapped_column(JSON, default=dict)
    data_quality: Mapped[dict] = mapped_column(JSON, default=dict)
    params: Mapped[dict] = mapped_column(JSON, default=dict)
    is_active: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_now)


class TaskLog(Base):
    """Daily checklist + therapy timers. Missed tasks feed the doctor's 'not recording' view."""

    __tablename__ = "task_logs"
    __table_args__ = (UniqueConstraint("patient_id", "day", "task"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    patient_id: Mapped[int] = mapped_column(ForeignKey("patients.id"), index=True)
    day: Mapped[date] = mapped_column(Date)
    task: Mapped[str] = mapped_column(String(20))  # sugar_test | medicines | foot_check | nail_skin_check | foot_massage | leg_raise | meals
    done_at: Mapped[datetime] = mapped_column(DateTime, default=_now)
    minutes: Mapped[int | None] = mapped_column(Integer, nullable=True)
