import os
import sys
from pathlib import Path

os.environ["DATABASE_URL"] = os.getenv("TEST_DATABASE_URL", "sqlite:///./test.db")
os.environ["ADMIN_TOKEN"] = "test-admin"
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import pytest
from fastapi.testclient import TestClient

from app.db import Base, engine
from app.main import app


@pytest.fixture()
def client():
    Base.metadata.drop_all(engine)
    with TestClient(app) as c:
        yield c
    Base.metadata.drop_all(engine)


@pytest.fixture()
def hew_headers(client):
    r = client.post("/admin/health-workers", json={"name": "Almaz", "org_unit_uid": "OrgUnit0001"},
                    headers={"X-Admin-Token": "test-admin"})
    assert r.status_code == 200
    return {"X-Device-Token": r.json()["device_token"]}
