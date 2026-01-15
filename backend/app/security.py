import hashlib
import secrets

from fastapi import Depends, Header, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from .config import settings
from .db import get_db
from .models import HealthWorker


def hash_token(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def current_hew(x_device_token: str = Header(...), db: Session = Depends(get_db)) -> HealthWorker:
    hew = db.scalar(select(HealthWorker).where(HealthWorker.token_hash == hash_token(x_device_token)))
    if hew is None:
        raise HTTPException(status_code=401, detail="Unknown device token")
    return hew


def require_admin(x_admin_token: str = Header(...)) -> None:
    if not secrets.compare_digest(x_admin_token.encode(), settings.admin_token.encode()):
        raise HTTPException(status_code=403, detail="Admin token required")
