"""Monthly aggregate reporting to DHIS2 (the platform behind Ethiopia's HMIS).

Builds a dataValueSet (one value per org unit x data element) from synced visits
and POSTs it to /api/dataValueSets. Supports dry-run so payloads can be validated
with the DHIS2 team before anything is imported.
"""
from collections import Counter
from datetime import UTC, datetime

import httpx
from sqlalchemy import select
from sqlalchemy.orm import Session

from .config import settings
from .models import HealthWorker, Visit

# classification -> DHIS2 data element UID (placeholder UIDs; map to the real HMIS metadata)
DATA_ELEMENTS = {
    "severe_illness": "hewSevIll01",
    "pneumonia": "hewPneumo01",
    "diarrhoea": "hewDiarrh01",
    "persistent_diarrhoea": "hewPerDia01",
    "malaria": "hewMalari01",
    "prolonged_fever": "hewProFev01",
    "severe_acute_malnutrition": "hewSAM00001",
    "moderate_acute_malnutrition": "hewMAM00001",
    "no_danger_signs": "hewNoDang01",
}


def period_bounds(period: str) -> tuple[datetime, datetime]:
    """'202612' -> [2026-12-01, 2027-01-01) in UTC."""
    if not (len(period) == 6 and period.isdigit() and 1 <= int(period[4:]) <= 12):
        raise ValueError("period must be YYYYMM")
    year, month = int(period[:4]), int(period[4:])
    start = datetime(year, month, 1, tzinfo=UTC)
    end = datetime(year + (month == 12), month % 12 + 1, 1, tzinfo=UTC)
    return start, end


def build_data_value_set(db: Session, period: str) -> dict:
    start, end = period_bounds(period)
    rows = db.execute(
        select(HealthWorker.org_unit_uid, Visit.classification)
        .join(HealthWorker, Visit.hew_id == HealthWorker.id)
        .where(Visit.recorded_at >= start, Visit.recorded_at < end)
    ).all()
    counts = Counter((org, cls) for org, cls in rows if cls in DATA_ELEMENTS)
    values = [
        {"dataElement": DATA_ELEMENTS[cls], "orgUnit": org, "period": period, "value": str(n)}
        for (org, cls), n in sorted(counts.items())
    ]
    return {"dataSet": settings.dhis2_dataset_uid, "period": period, "dataValues": values}


def push(payload: dict, dry_run: bool = True, client: httpx.Client | None = None) -> dict:
    if not settings.dhis2_base_url:
        raise RuntimeError("DHIS2_BASE_URL is not configured")
    own = client is None
    client = client or httpx.Client(timeout=30)
    try:
        resp = client.post(
            f"{settings.dhis2_base_url.rstrip('/')}/api/dataValueSets",
            params={"dryRun": str(dry_run).lower(), "importStrategy": "CREATE_AND_UPDATE"},
            json=payload,
            auth=(settings.dhis2_username or "", settings.dhis2_password or ""),
        )
        resp.raise_for_status()
        return resp.json()
    finally:
        if own:
            client.close()
