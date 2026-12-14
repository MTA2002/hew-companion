import dataclasses
import uuid
from datetime import UTC, datetime, timedelta

import httpx
import pytest

from app import dhis2, llm
from app.triage import TriageResult

NOW = datetime(2026, 12, 10, 9, 0, tzinfo=UTC)


def visit(uid=None, rr=45, updated=NOW):
    return {"client_uuid": uid or str(uuid.uuid4()), "age_months": 24, "sex": "F",
            "findings": {"cough": True, "respiratory_rate": rr},
            "recorded_at": NOW.isoformat(), "client_updated_at": updated.isoformat()}


def test_requires_device_token(client):
    assert client.post("/assess/child", json={"age_months": 12, "findings": {}}).status_code == 422
    r = client.post("/assess/child", json={"age_months": 12, "findings": {}}, headers={"X-Device-Token": "nope"})
    assert r.status_code == 401


def test_assess_returns_template_without_llm(client, hew_headers):
    r = client.post("/assess/child", json={"age_months": 24, "findings": {"cough": True, "respiratory_rate": 45}},
                    headers=hew_headers)
    body = r.json()
    assert body["classification"] == "pneumonia" and body["explanation_source"] == "template"


def test_push_is_idempotent_and_last_write_wins(client, hew_headers):
    v = visit()
    for _ in range(2):  # retry after a dropped connection
        client.post("/sync/push", json={"visits": [v]}, headers=hew_headers)
    pulled = client.get("/sync/pull", headers=hew_headers).json()["visits"]
    assert len(pulled) == 1 and pulled[0]["classification"] == "pneumonia"

    older = visit(v["client_uuid"], rr=30, updated=NOW - timedelta(hours=1))
    r = client.post("/sync/push", json={"visits": [older]}, headers=hew_headers).json()
    assert r["skipped_stale"] == [v["client_uuid"]]

    newer = visit(v["client_uuid"], rr=30, updated=NOW + timedelta(hours=1))
    client.post("/sync/push", json={"visits": [newer]}, headers=hew_headers)
    assert client.get("/sync/pull", headers=hew_headers).json()["visits"][0]["classification"] == "no_danger_signs"


def test_pull_since_returns_only_changes(client, hew_headers):
    first = client.get("/sync/pull", headers=hew_headers).json()
    assert len(first["modules"]) == 2  # seeded learning modules
    second = client.get("/sync/pull", params={"since": first["server_time"]}, headers=hew_headers).json()
    assert second["modules"] == [] and second["visits"] == []


def test_quiz_attempts_and_training_progress(client, hew_headers):
    q = {"client_uuid": str(uuid.uuid4()), "module_slug": "counting-breaths", "score": 1, "max_score": 2,
         "completed_at": NOW.isoformat()}
    client.post("/sync/push", json={"quiz_attempts": [q, q]}, headers=hew_headers)
    prog = client.get("/admin/training-progress", headers={"X-Admin-Token": "test-admin"}).json()
    assert prog == [{"module": "counting-breaths", "attempts": 1, "avg_score_pct": 50.0}]


def test_dhis2_payload_and_push(client, hew_headers, monkeypatch):
    client.post("/sync/push", json={"visits": [visit(), visit(), visit(rr=30)]}, headers=hew_headers)
    r = client.post("/admin/dhis2/export", params={"period": "202612", "preview_only": True},
                    headers={"X-Admin-Token": "test-admin"}).json()
    values = {d["dataElement"]: d["value"] for d in r["payload"]["dataValues"]}
    assert values == {"hewPneumo01": "2", "hewNoDang01": "1"}

    seen = {}

    def handler(request: httpx.Request):
        seen["url"] = str(request.url)
        return httpx.Response(200, json={"status": "SUCCESS", "importCount": {"imported": 2}})

    monkeypatch.setattr(dhis2, "settings", dataclasses.replace(dhis2.settings, dhis2_base_url="https://dhis2.example.org"))
    out = dhis2.push(r["payload"], dry_run=True, client=httpx.Client(transport=httpx.MockTransport(handler)))
    assert out["status"] == "SUCCESS" and "dryRun=true" in seen["url"]


def test_bad_period_rejected(client):
    r = client.post("/admin/dhis2/export", params={"period": "2026-12", "preview_only": True},
                    headers={"X-Admin-Token": "test-admin"})
    assert r.status_code == 422


def test_llm_success_and_failure_fallback(monkeypatch):
    result = TriageResult("pneumonia", "yellow", ["fast breathing"], ["amoxicillin"])
    monkeypatch.setattr(llm, "settings", dataclasses.replace(llm.settings, llm_base_url="https://llm.example.org/v1",
                                                             llm_api_key="k"))
    ok = httpx.Client(transport=httpx.MockTransport(
        lambda req: httpx.Response(200, json={"choices": [{"message": {"content": "Explained."}}]})))
    assert llm.explain(result, "am", client=ok) == ("Explained.", "llm")
    down = httpx.Client(transport=httpx.MockTransport(lambda req: httpx.Response(503)))
    assert llm.explain(result, "am", client=down)[1] == "template"


def test_dhis2_push_requires_configuration(client):
    r = client.post("/admin/dhis2/export", params={"period": "202612"}, headers={"X-Admin-Token": "test-admin"})
    assert r.status_code == 503


def test_new_module_version_is_pulled_again(client, hew_headers):
    from app.db import SessionLocal
    from app.seed import seed_modules

    first = client.get("/sync/pull", headers=hew_headers).json()
    with SessionLocal() as db:
        from app.models import LearningModule
        mod = db.query(LearningModule).filter_by(slug="counting-breaths").one()
        mod.version = 0  # pretend the server had an older version, then re-seed v1
        db.commit()
        seed_modules(db)
    again = client.get("/sync/pull", params={"since": first["server_time"]}, headers=hew_headers).json()
    assert [m["slug"] for m in again["modules"]] == ["counting-breaths"]


def test_admin_requires_correct_token(client):
    r = client.get("/admin/training-progress", headers={"X-Admin-Token": "wrong"})
    assert r.status_code == 403


@pytest.mark.parametrize("bad", [{"module_slug": "x" * 65}, {"score": 3}])
def test_bad_quiz_attempt_is_rejected(client, hew_headers, bad):
    q = {"client_uuid": str(uuid.uuid4()), "module_slug": "counting-breaths", "score": 1, "max_score": 2,
         "completed_at": NOW.isoformat(), **bad}
    assert client.post("/sync/push", json={"quiz_attempts": [q]}, headers=hew_headers).status_code == 422


def test_over_long_worker_name_is_rejected(client):
    r = client.post("/admin/health-workers", json={"name": "x" * 121, "org_unit_uid": "OrgUnit0001"},
                    headers={"X-Admin-Token": "test-admin"})
    assert r.status_code == 422


BAD_REPLIES = [httpx.Response(409, json={"status": "WARNING"}), httpx.Response(200, text="<html>")]


@pytest.mark.parametrize("response", BAD_REPLIES)
def test_dhis2_failure_is_reported_as_bad_gateway(client, monkeypatch, response):
    monkeypatch.setattr(dhis2, "settings", dataclasses.replace(dhis2.settings, dhis2_base_url="https://dhis2.example.org"))
    real = httpx.Client
    monkeypatch.setattr(dhis2.httpx, "Client",
                        lambda **_: real(transport=httpx.MockTransport(lambda req: response)))
    # TestClient subclasses the original httpx.Client, so only DHIS2 calls use the mock.
    r = client.post("/admin/dhis2/export", params={"period": "202612"}, headers={"X-Admin-Token": "test-admin"})
    assert r.status_code == 502


@pytest.mark.parametrize("content", [None, 5])
def test_llm_unusable_content_falls_back(monkeypatch, content):
    monkeypatch.setattr(llm, "settings", dataclasses.replace(llm.settings, llm_base_url="https://llm.example.org/v1",
                                                             llm_api_key="k"))
    odd = httpx.Client(transport=httpx.MockTransport(
        lambda req: httpx.Response(200, json={"choices": [{"message": {"content": content}}]})))
    assert llm.explain(TriageResult("pneumonia", "yellow"), "am", client=odd)[1] == "template"
