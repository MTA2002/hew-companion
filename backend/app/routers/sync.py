"""Offline-first sync. Devices push queued records and pull changes since their last sync.

* Idempotent: records are keyed by a client-generated UUID, so retries after a dropped
  connection never create duplicates.
* Conflict rule: last write wins on client_updated_at; stale pushes are reported back.
"""
from datetime import UTC, datetime

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import HealthWorker, LearningModule, QuizAttempt, Visit, utcnow
from ..schemas import ModuleOut, PullOut, PushIn, PushOut, VisitOut
from ..security import current_hew
from ..timeutil import as_utc
from ..triage import classify_child

router = APIRouter(prefix="/sync", tags=["sync"])


@router.post("/push", response_model=PushOut)
def push(body: PushIn, hew: HealthWorker = Depends(current_hew), db: Session = Depends(get_db)) -> PushOut:
    accepted, stale = [], []
    for v in body.visits:
        existing = db.scalar(select(Visit).where(Visit.client_uuid == v.client_uuid))
        if existing and (
            existing.hew_id != hew.id or as_utc(existing.client_updated_at) >= as_utc(v.client_updated_at)
        ):
            stale.append(v.client_uuid)
            continue
        # Re-run the rules server-side so reports never depend on an outdated app version.
        result = classify_child(v.age_months, v.findings.model_dump())
        visit = existing or Visit(client_uuid=v.client_uuid, hew_id=hew.id)
        visit.age_months, visit.sex = v.age_months, v.sex
        visit.findings = v.findings.model_dump()
        visit.classification, visit.urgency = result.classification, result.urgency
        visit.recorded_at, visit.client_updated_at = as_utc(v.recorded_at), as_utc(v.client_updated_at)
        visit.server_updated_at = utcnow()
        db.add(visit)
        db.flush()  # make it visible to duplicates later in the same batch
        accepted.append(v.client_uuid)
    for q in body.quiz_attempts:
        if db.scalar(select(QuizAttempt).where(QuizAttempt.client_uuid == q.client_uuid)):
            accepted.append(q.client_uuid)  # already stored: acknowledge so the device clears it
            continue
        db.add(QuizAttempt(hew_id=hew.id, **{**q.model_dump(), "completed_at": as_utc(q.completed_at)}))
        db.flush()
        accepted.append(q.client_uuid)
    db.commit()
    return PushOut(accepted=accepted, skipped_stale=stale, server_time=utcnow())


@router.get("/pull", response_model=PullOut)
def pull(
    since: datetime | None = None, hew: HealthWorker = Depends(current_hew), db: Session = Depends(get_db)
) -> PullOut:
    # Take the watermark before reading so a change committed during this request is
    # picked up by the next pull instead of being skipped.
    server_time = utcnow()
    since = as_utc(since) if since else datetime(1970, 1, 1, tzinfo=UTC)
    visits = db.scalars(select(Visit).where(Visit.hew_id == hew.id, Visit.server_updated_at > since)).all()
    modules = db.scalars(select(LearningModule).where(LearningModule.updated_at > since)).all()
    return PullOut(
        visits=[VisitOut.model_validate(v, from_attributes=True) for v in visits],
        modules=[ModuleOut.model_validate(m, from_attributes=True) for m in modules],
        server_time=server_time,
    )
