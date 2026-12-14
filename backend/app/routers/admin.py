import secrets
from typing import Literal

import httpx
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from .. import dhis2
from ..db import get_db
from ..models import HealthWorker, QuizAttempt
from ..security import hash_token, require_admin

router = APIRouter(prefix="/admin", tags=["admin"], dependencies=[Depends(require_admin)])


class HewIn(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    org_unit_uid: str = Field(min_length=11, max_length=11)
    language: Literal["am", "om", "ti", "en"] = "am"


@router.post("/health-workers")
def register_hew(body: HewIn, db: Session = Depends(get_db)) -> dict:
    token = secrets.token_urlsafe(24)
    hew = HealthWorker(**body.model_dump(), token_hash=hash_token(token))
    db.add(hew)
    db.commit()
    # The device token is shown once and provisioned onto the phone (e.g. via QR code).
    return {"id": hew.id, "device_token": token}


@router.get("/training-progress")
def training_progress(db: Session = Depends(get_db)) -> list[dict]:
    rows = db.execute(
        select(QuizAttempt.module_slug, func.count(), func.avg(QuizAttempt.score * 100.0 / QuizAttempt.max_score))
        .group_by(QuizAttempt.module_slug)
    ).all()
    return [{"module": m, "attempts": n, "avg_score_pct": round(avg, 1)} for m, n, avg in rows]


@router.post("/dhis2/export")
def dhis2_export(period: str, dry_run: bool = True, preview_only: bool = False, db: Session = Depends(get_db)) -> dict:
    try:
        payload = dhis2.build_data_value_set(db, period)
    except ValueError as e:
        raise HTTPException(422, str(e)) from e
    if preview_only:
        return {"payload": payload}
    try:
        return {"payload": payload, "dhis2_response": dhis2.push(payload, dry_run=dry_run)}
    except RuntimeError as e:
        raise HTTPException(503, str(e)) from e
    except httpx.HTTPStatusError as e:  # e.g. 409 with an import conflict report
        raise HTTPException(502, f"DHIS2 returned {e.response.status_code}: {e.response.text[:2000]}") from e
    except (httpx.HTTPError, ValueError) as e:  # unreachable, timed out, or not JSON
        raise HTTPException(502, f"Could not get a valid response from DHIS2 ({type(e).__name__})") from e
