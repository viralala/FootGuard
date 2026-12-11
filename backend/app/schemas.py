from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, Field

Lang = Literal["en", "hi"]


class LoginIn(BaseModel):
    phone: str
    password: str


class RegisterIn(BaseModel):
    name: str
    phone: str = Field(min_length=10, max_length=15)
    password: str = Field(min_length=6)
    otp: str = Field(description="Demo mode accepts 123456")
    language: Lang = "hi"
    age: int | None = None
    sex: str | None = None
    diabetes_type: Literal["T1", "T2"] = "T2"
    years_since_diagnosis: int | None = None
    past_ulcer: bool = False
    past_amputation: bool = False
    clinic_code: str | None = Field(None, description="Links the patient to a doctor. Demo: DOC1 or DOC2")
    emergency_contact: str | None = None
    caregiver_name: str | None = None
    caregiver_phone: str | None = None
    caregiver_consent: bool = False
    consent: bool = Field(description="Patient accepted the data/consent screen")


class ProfileUpdate(BaseModel):
    language: Lang | None = None
    emergency_contact: str | None = None
    caregiver_name: str | None = None
    caregiver_phone: str | None = None
    caregiver_consent: bool | None = None
    medicines: list[str] | None = None


class GlucoseIn(BaseModel):
    taken_on: date
    place: Literal["home", "lab", "clinic", "hospital"] = "home"
    region: str | None = None
    test_type: Literal["fasting", "pp", "random", "hba1c"]
    value: float = Field(gt=0)
    photo_url: str | None = None


class CheckinIn(BaseModel):
    burning: bool = False
    redness: bool = False
    wound: bool = False
    discomfort: bool = False
    wore_insole: bool = True
    discharge: bool = False
    fever: bool = False
    numbness_score: int | None = Field(None, ge=0, le=10)
    note: str | None = None


class TouchTestIn(BaseModel):
    answers: dict[str, bool] = Field(description='Keys L_hallux, L_toe3, L_toe5, R_hallux, R_toe3, R_toe5; true = felt')
    numbness_score: int | None = Field(None, ge=0, le=10)


class TaskDoneIn(BaseModel):
    minutes: int | None = None


class ChatIn(BaseModel):
    text: str = Field(min_length=1, max_length=2000)
    language: Lang | None = None


class AppointmentIn(BaseModel):
    starts_at: datetime
    kind: Literal["in_person", "video"] = "in_person"
    reason: str | None = None


class AppointmentUpdate(BaseModel):
    starts_at: datetime | None = None
    status: Literal["requested", "booked", "done", "cancelled", "no_show"] | None = None


class Frame(BaseModel):
    """One frame from one shoe. Arrays follow sensors.PRESSURE_SITES / TEMP_SITES order."""

    shoe: Literal["L", "R"]
    ts: datetime | None = None
    p: list[float | None] = Field(min_length=6, max_length=6, description="kPa: hallux, met1, met3, met5, midfoot, heel")
    t: list[float | None] = Field(min_length=3, max_length=3, description="°C: hallux, met1, heel")
    rh: float | None = None
    steps: int = 0
    battery: float | None = None
    interval_s: int = 60


class FrameBatchIn(BaseModel):
    frames: list[Frame] = Field(min_length=1, max_length=5000)
    source: Literal["live", "simulated"] = "live"
    transport: Literal["ble", "serial", "http", "simulated"] = "ble"
    device_ids: dict[str, str] | None = None
    firmware: str | None = None


class DeviceBatchIn(FrameBatchIn):
    patient_id: int


class CarePlanIn(BaseModel):
    glucose_low: float | None = None
    glucose_high: float | None = None
    glucose_very_high: float | None = None
    pressure_limit_kpa: float | None = None
    wear_target_hours: float | None = None
    delta_t_threshold_c: float | None = None
    massage_enabled: bool | None = None
    massage_minutes: int | None = None
    leg_raise_enabled: bool | None = None
    leg_raise_minutes: int | None = None
    touch_test_every_days: int | None = None
    follow_up_instructions: str | None = None


class NoteIn(BaseModel):
    text: str = Field(min_length=1)


class ReplyIn(BaseModel):
    text: str = Field(min_length=1)


class TrainIn(BaseModel):
    dataset_id: str = Field(description='An id from /api/ml/upload, or "seed" for the demo database')
    kind: Literal["isolation_forest", "random_forest", "xgboost"] = "isolation_forest"
    activate: bool = True


class PredictIn(BaseModel):
    dataset_id: str
    model_version: str | None = None


class IVRIn(BaseModel):
    patient_id: int
    answers: dict[str, str] = Field(default_factory=dict, description='{"sugar": "1", "wound": "2", "shoes": "1"}; empty = no answer')
    attempts: int = 1
    reason: str = "scheduled_check_in"


class InjectIn(BaseModel):
    patient_id: int
    kind: Literal["hotspot", "forefoot_load", "activity_spike", "low_wear", "clear"] = "hotspot"
    foot: Literal["L", "R"] = "L"
    site: str = "met1"
    magnitude: float = 3.0
    days: int = Field(2, ge=1, le=7, description="How many days back the change started (2 = trips the 2-day ΔT rule)")
