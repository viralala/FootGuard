from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parent.parent
REPO_DIR = BACKEND_DIR.parent


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=BACKEND_DIR / ".env", extra="ignore")

    app_name: str = "FootGuard 360 AI"  # brand not final: see docs/06-OPEN-QUESTIONS.md
    demo_mode: bool = True  # every response carries data_mode + the demo ribbon flag

    database_url: str = f"sqlite:///{(BACKEND_DIR / 'footguard.db').as_posix()}"
    jwt_secret: str = "dev-only-change-me-to-a-long-random-string-in-env"  # override in .env for anything shared
    jwt_expiry_minutes: int = 60 * 24 * 7
    cors_origins: str = "*"
    device_key: str = "dev-device-key"  # shared key for gateway uploads (Raspberry Pi / ESP32 Wi-Fi)

    models_dir: Path = BACKEND_DIR / "models_store"
    uploads_dir: Path = BACKEND_DIR / "uploads"
    content_dir: Path = REPO_DIR / "shared" / "content"

    seed_on_startup: bool = True  # create demo users + 60 days of synthetic history if the DB is empty
    seed_days: int = 60

    # Clinical defaults from the PRD. The doctor can override per patient in the care plan.
    delta_t_threshold_c: float = 2.2
    delta_t_consecutive_days: int = 2
    glucose_low_mgdl: float = 70
    glucose_very_high_mgdl: float = 300
    wear_target_hours: float = 6
    low_wear_days: int = 3
    no_sync_hours: int = 48
    pressure_limit_kpa: float = 450  # placeholder: medicos/podiatrist to set (open question)
    humidity_high_pct: float = 80


@lru_cache
def get_settings() -> Settings:
    return Settings()
