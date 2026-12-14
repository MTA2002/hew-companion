"""LLM-generated counselling explanations with a safe, deterministic fallback.

Guardrails:
* The rule engine's classification and actions are passed in as fixed facts.
* The model is asked only to explain them in plain language for the caregiver.
* Any error, timeout or missing configuration returns a template explanation,
  so the feature keeps working in the field with no connectivity or API budget.
"""
import httpx

from .config import settings
from .triage import TriageResult

SYSTEM_PROMPT = (
    "You help Ethiopian Health Extension Workers counsel caregivers. "
    "You are given a classification and actions decided by a validated protocol. "
    "Never change, add or remove a classification, medicine or dose. "
    "Explain the decision in at most 4 short, kind sentences the HEW can read aloud, "
    "in the requested language. If the urgency is red, stress going to the health centre today."
)

LANG_NAMES = {"am": "Amharic", "om": "Afaan Oromo", "ti": "Tigrinya", "en": "English"}


def template_explanation(result: TriageResult) -> str:
    lead = {
        "red": "This child needs to go to the health centre today.",
        "yellow": "This child can be treated at the health post.",
        "green": "This child can be cared for at home.",
    }[result.urgency]
    why = "; ".join(result.reasons) if result.reasons else "No danger signs were found"
    return f"{lead} Reason: {why}. Next steps: {'; '.join(result.actions)}."


def explain(result: TriageResult, language: str = "en", client: httpx.Client | None = None) -> tuple[str, str]:
    """Return (text, source) where source is 'llm' or 'template'."""
    if not (settings.llm_base_url and settings.llm_api_key):
        return template_explanation(result), "template"
    payload = {
        "model": settings.llm_model,
        "temperature": 0.2,
        "max_tokens": 300,
        "messages": [
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": (
                f"Language: {LANG_NAMES.get(language, 'English')}\n"
                f"Classification: {result.classification}\nUrgency: {result.urgency}\n"
                f"Reasons: {result.reasons}\nActions: {result.actions}"
            )},
        ],
    }
    own_client = client is None
    client = client or httpx.Client(timeout=settings.llm_timeout_s)
    try:
        resp = client.post(
            f"{settings.llm_base_url.rstrip('/')}/chat/completions",
            json=payload,
            headers={"Authorization": f"Bearer {settings.llm_api_key}"},
        )
        resp.raise_for_status()
        text = resp.json()["choices"][0]["message"]["content"].strip()
        return (text, "llm") if text else (template_explanation(result), "template")
    except (httpx.HTTPError, KeyError, IndexError, TypeError, AttributeError, ValueError):
        return template_explanation(result), "template"
    finally:
        if own_client:
            client.close()
