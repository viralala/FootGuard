import os
import tempfile
from pathlib import Path

import pytest

_tmp = Path(tempfile.mkdtemp(prefix="footguard-test-"))
os.environ["DATABASE_URL"] = f"sqlite:///{(_tmp / 'test.db').as_posix()}"
os.environ["MODELS_DIR"] = str(_tmp / "models")
os.environ["UPLOADS_DIR"] = str(_tmp / "uploads")
os.environ["SEED_DAYS"] = "35"
os.environ["SEED_ON_STARTUP"] = "true"

from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402


@pytest.fixture(scope="session")
def client():
    with TestClient(app) as c:  # lifespan seeds the demo world once
        yield c


def login(client, phone: str) -> dict:
    r = client.post("/api/auth/login", json={"phone": phone, "password": "demo1234"})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['token']}"}


@pytest.fixture(scope="session")
def doctor(client):
    return login(client, "8000000001")


@pytest.fixture(scope="session")
def ids(client, doctor):
    pts = client.get("/api/doctor/patients", headers=doctor).json()["patients"]
    return {p["persona"]: p["id"] for p in pts}
