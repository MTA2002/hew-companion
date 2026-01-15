from datetime import UTC, datetime

from sqlalchemy import JSON, DateTime, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from .db import Base


def utcnow() -> datetime:
    return datetime.now(UTC)


class HealthWorker(Base):
    """A Health Extension Worker (HEW) and the health post (DHIS2 org unit) they serve."""

    __tablename__ = "health_workers"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(120))
    org_unit_uid: Mapped[str] = mapped_column(String(11), index=True)
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    language: Mapped[str] = mapped_column(String(5), default="am")


class Visit(Base):
    """A household visit / sick-child assessment recorded on the device, possibly offline."""

    __tablename__ = "visits"
    __table_args__ = (UniqueConstraint("client_uuid", name="uq_visit_client_uuid"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    client_uuid: Mapped[str] = mapped_column(String(36), index=True)
    hew_id: Mapped[int] = mapped_column(ForeignKey("health_workers.id"), index=True)
    age_months: Mapped[int] = mapped_column(Integer)
    sex: Mapped[str] = mapped_column(String(1))
    findings: Mapped[dict] = mapped_column(JSON)
    classification: Mapped[str] = mapped_column(String(32), index=True)
    urgency: Mapped[str] = mapped_column(String(8))
    recorded_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    client_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    server_updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, index=True)


class LearningModule(Base):
    """Bite-sized refresher training (OppiaMobile-style) cached on the device for offline use."""

    __tablename__ = "learning_modules"
    id: Mapped[int] = mapped_column(primary_key=True)
    slug: Mapped[str] = mapped_column(String(64), unique=True)
    title: Mapped[str] = mapped_column(String(200))
    language: Mapped[str] = mapped_column(String(5), default="en")
    version: Mapped[int] = mapped_column(Integer, default=1)
    content: Mapped[dict] = mapped_column(JSON)  # {"lessons": [...], "quiz": [...]}
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, index=True)


class QuizAttempt(Base):
    __tablename__ = "quiz_attempts"
    __table_args__ = (UniqueConstraint("client_uuid", name="uq_quiz_client_uuid"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    client_uuid: Mapped[str] = mapped_column(String(36))
    hew_id: Mapped[int] = mapped_column(ForeignKey("health_workers.id"), index=True)
    module_slug: Mapped[str] = mapped_column(String(64), index=True)
    score: Mapped[int] = mapped_column(Integer)
    max_score: Mapped[int] = mapped_column(Integer)
    completed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
