# HEW Companion

Offline-first clinical decision support and micro-learning for Ethiopia's Health Extension Workers (HEWs).

A HEW assesses a sick child (2-59 months) on an Android phone with **no connection required**. The app classifies the child using IMCI/iCCM-style danger-sign rules, shows what to do now, and saves the visit locally. When the phone reaches a network it syncs visits and quiz results to a FastAPI backend. The backend generates caregiver explanations in Amharic, Afaan Oromo or Tigrinya with an LLM, and reports monthly aggregates to DHIS2.

> **Portfolio project, not for clinical use.** Rules are simplified from public WHO IMCI material. A real deployment must use the Ministry of Health's approved iCCM chart booklet and go through clinical validation.

## Try the app

On an Android phone, download [hew-companion.apk](https://github.com/MTA2002/hew-companion/releases/latest/download/hew-companion.apk), open it and allow installation from your browser. Assessment, saved visits and lessons work offline. Syncing and caregiver explanations need the backend (below).

The link works once a build has been published with `bash mobile/tool/publish_apk.sh` (needs Flutter, the Android SDK and the GitHub CLI).

## Architecture

```
 Android app (Flutter)                       Backend (FastAPI, Docker)                External
 ───────────────────────                     ──────────────────────────                ────────
 Assess  ──► on-device rules ──► SQLite ──┐
 Learn   ──► cached lessons, quizzes      │  POST /sync/push   (idempotent, LWW)
 Visits  ──► sync queue  ─────────────────┼─►GET  /sync/pull   (delta since last)
                                          │  POST /assess/child ──► rules ──► LLM ──► OpenAI-compatible API
                                          │                        (LLM only explains, never decides)
                                          │  POST /admin/dhis2/export ─────────────► DHIS2 /api/dataValueSets
                                          │  GET  /admin/training-progress
                                          └─ PostgreSQL
```

## Design decisions

| Problem | Decision |
|---|---|
| Health posts often have no signal | Classification runs on the phone. Records are written to SQLite first and the network is optional. |
| Retries on flaky networks create duplicates | Every record carries a client-generated UUID, so pushing it twice changes nothing. |
| Bad input blocking the sync queue | The app checks the same value ranges as the server before saving, and any change to the form clears the result, so what's saved always matches what was shown. |
| Two edits of the same record | Last write wins on `client_updated_at`. Stale pushes are reported back, not silently dropped. |
| LLM hallucinating a diagnosis or dose | The rule engine decides. The LLM only receives the fixed result and is told to explain it, never change it. Any LLM error or timeout falls back to a template. |
| Two server workers starting together | `python -m app.bootstrap` creates tables and seeds content once, before the workers start. |
| Old app versions in the field | The server re-runs the rules on sync, so reports are always computed with current logic. |
| Device and server rules drifting apart | The Dart and Python rule engines share mirrored test cases (`mobile/test/triage_test.dart`, `backend/tests/test_triage.py`). |
| Reporting into the national HMIS | DHIS2 `dataValueSets` export with a dry-run mode, so payloads can be validated with the HMIS team before import. |
| Low-end phones used outdoors | Large text, high-contrast red, yellow and green result cards, a breath-counter timer, and short lessons. |

## Run the backend

```bash
cp .env.example .env            # optional: add LLM and DHIS2 settings
docker compose up --build       # API on http://localhost:8000, docs at /docs

# register a HEW and get a device token
curl -X POST localhost:8000/admin/health-workers -H "X-Admin-Token: change-me" \
     -H "Content-Type: application/json" -d '{"name":"Almaz","org_unit_uid":"OrgUnit0001"}'
```

Tests:

```bash
cd backend && pip install -r requirements.txt && pytest -q
```

## Run the app

```bash
cd mobile
bash tool/setup_android.sh       # generates android/ and sets INTERNET + debug-only http permissions
flutter pub get && flutter test && flutter run
```

In **Settings**, enter the server URL and device token. Use `http://10.0.2.2:8000` from the Android emulator. Release builds accept only `https://` servers.

## CI/CD

* `.github/workflows/ci.yml` runs on every push: ruff and pytest for the backend, a Docker image build, then Flutter analyze, tests and a debug APK uploaded as an artifact.
* `.github/workflows/release.yml` runs when a `v*` tag is pushed. It builds split-per-ABI release APKs and attaches them to a GitHub Release. These are signed with the debug key, which is fine for testing. A production rollout needs a real keystore kept in GitHub Secrets.

## Docs

* [Field training guide](docs/training-guide.md): half-day session plan for HEWs and supervisors.
* [Designing for low connectivity](docs/ux-low-connectivity.md)
* [Deployment runbook](docs/deployment.md): Linux server, TLS, backups, monitoring and DHIS2 go-live.

## Stack

Python · FastAPI · SQLAlchemy · PostgreSQL · Flutter/Dart · SQLite (sqflite) · Docker · GitHub Actions · DHIS2 Web API · OpenAI-compatible LLM APIs
