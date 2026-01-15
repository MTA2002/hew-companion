from fastapi import APIRouter, Depends

from ..llm import explain
from ..models import HealthWorker
from ..schemas import AssessIn, AssessOut
from ..security import current_hew
from ..triage import classify_child

router = APIRouter(prefix="/assess", tags=["decision-support"])


@router.post("/child", response_model=AssessOut)
def assess_child(body: AssessIn, hew: HealthWorker = Depends(current_hew)) -> AssessOut:
    result = classify_child(body.age_months, body.findings.model_dump())
    text, source = explain(result, body.language)
    return AssessOut(**result.__dict__, explanation=text, explanation_source=source)
