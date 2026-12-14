from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field, model_validator


class Findings(BaseModel):
    unable_to_drink_or_breastfeed: bool = False
    vomits_everything: bool = False
    convulsions: bool = False
    lethargic_or_unconscious: bool = False
    chest_indrawing: bool = False
    cough: bool = False
    respiratory_rate: int | None = Field(None, ge=5, le=150)
    diarrhoea_days: int = Field(0, ge=0, le=60)
    fever: bool = False
    fever_days: int = Field(0, ge=0, le=60)
    malaria_rdt: Literal["positive", "negative"] | None = None
    muac_mm: int | None = Field(None, ge=60, le=250)


class AssessIn(BaseModel):
    age_months: int = Field(ge=0, le=216)
    findings: Findings
    language: Literal["am", "om", "ti", "en"] = "en"


class AssessOut(BaseModel):
    classification: str
    urgency: str
    reasons: list[str]
    actions: list[str]
    explanation: str
    explanation_source: Literal["llm", "template"]
    disclaimer: str = "Decision support only. Follow the national iCCM protocol and refer when in doubt."


class VisitIn(BaseModel):
    client_uuid: str = Field(min_length=36, max_length=36)
    age_months: int = Field(ge=0, le=216)
    sex: Literal["F", "M"]
    findings: Findings
    recorded_at: datetime
    client_updated_at: datetime


class VisitOut(VisitIn):
    classification: str
    urgency: str
    server_updated_at: datetime


class QuizAttemptIn(BaseModel):
    client_uuid: str = Field(min_length=36, max_length=36)
    module_slug: str = Field(min_length=1, max_length=64)
    score: int = Field(ge=0, le=1000)
    max_score: int = Field(gt=0, le=1000)
    completed_at: datetime

    @model_validator(mode="after")
    def score_within_max(self):
        if self.score > self.max_score:
            raise ValueError("score cannot exceed max_score")
        return self


class PushIn(BaseModel):
    visits: list[VisitIn] = []
    quiz_attempts: list[QuizAttemptIn] = []


class PushOut(BaseModel):
    accepted: list[str]
    skipped_stale: list[str]
    server_time: datetime


class ModuleOut(BaseModel):
    slug: str
    title: str
    language: str
    version: int
    content: dict
    updated_at: datetime


class PullOut(BaseModel):
    visits: list[VisitOut]
    modules: list[ModuleOut]
    server_time: datetime
