"""Deterministic sick-child classification, loosely modelled on WHO IMCI/iCCM general danger signs.

The rule engine is the single source of truth for the classification and urgency.
The LLM layer (see llm.py) may only *explain* the result; it can never change it.

DEMO ONLY: this is a portfolio implementation, not a validated clinical protocol.
Real deployments must use the Ministry of Health's approved iCCM chart booklet.
"""
from dataclasses import dataclass, field

GENERAL_DANGER_SIGNS = {
    "unable_to_drink_or_breastfeed": "Not able to drink or breastfeed",
    "vomits_everything": "Vomits everything",
    "convulsions": "Convulsions",
    "lethargic_or_unconscious": "Lethargic or unconscious",
}


@dataclass
class TriageResult:
    classification: str
    urgency: str  # "red" = refer urgently, "yellow" = treat at health post, "green" = home care
    reasons: list[str] = field(default_factory=list)
    actions: list[str] = field(default_factory=list)


def fast_breathing_threshold(age_months: int) -> int:
    """Breaths per minute at or above which breathing is 'fast' (IMCI cut-offs)."""
    return 50 if age_months < 12 else 40


def classify_child(age_months: int, findings: dict) -> TriageResult:
    if not 2 <= age_months <= 59:
        return TriageResult(
            "out_of_scope", "red",
            ["Child is outside the 2-59 month range covered by this protocol"],
            ["Refer to health centre for assessment"],
        )

    danger = [label for key, label in GENERAL_DANGER_SIGNS.items() if findings.get(key)]
    if danger or findings.get("chest_indrawing"):
        reasons = danger + (["Chest indrawing"] if findings.get("chest_indrawing") else [])
        return TriageResult(
            "severe_illness", "red", reasons,
            ["Give first dose of pre-referral treatment per national protocol",
             "Refer URGENTLY to health centre", "Keep the child warm during transfer"],
        )

    reasons: list[str] = []
    actions: list[str] = []
    classification, urgency = "no_danger_signs", "green"

    rr = findings.get("respiratory_rate")
    if findings.get("cough") and rr is not None and rr >= fast_breathing_threshold(age_months):
        classification, urgency = "pneumonia", "yellow"
        reasons.append(f"Cough with fast breathing ({rr}/min, threshold {fast_breathing_threshold(age_months)})")
        actions.append("Treat with oral amoxicillin per national dosing chart; follow up in 3 days")

    if findings.get("diarrhoea_days", 0) >= 14:
        classification, urgency = "persistent_diarrhoea", "red"
        reasons.append("Diarrhoea for 14 days or more")
        actions.append("Refer to health centre")
    elif findings.get("diarrhoea_days", 0) > 0:
        if urgency == "green":
            classification, urgency = "diarrhoea", "yellow"
        reasons.append("Diarrhoea less than 14 days")
        actions.append("Give ORS and zinc; counsel on continued feeding")

    if findings.get("fever"):
        if findings.get("malaria_rdt") == "positive":
            if urgency != "red":
                classification, urgency = "malaria", "yellow"
            reasons.append("Fever with positive malaria RDT")
            actions.append("Treat with first-line antimalarial per national guideline")
        elif findings.get("malaria_rdt") == "negative":
            reasons.append("Fever with negative malaria RDT")
            actions.append("Malaria unlikely: look for other causes; follow up in 2 days if fever persists")
        elif findings.get("malaria_rdt") is None:
            reasons.append("Fever, malaria RDT not done")
            actions.append("Perform malaria RDT in malaria-risk areas")
        if findings.get("fever_days", 0) >= 7:
            classification, urgency = "prolonged_fever", "red"
            reasons.append("Fever for 7 days or more")
            actions.append("Refer to health centre")

    muac = findings.get("muac_mm")
    if muac is not None and age_months >= 6:
        if muac < 115:
            classification, urgency = "severe_acute_malnutrition", "red"
            reasons.append(f"MUAC {muac} mm (< 115 mm)")
            actions.append("Refer for SAM management")
        elif muac < 125 and urgency != "red":
            reasons.append(f"MUAC {muac} mm (115-124 mm, moderate)")
            actions.append("Enrol in supplementary feeding; counsel caregiver")
            if urgency == "green":
                classification, urgency = "moderate_acute_malnutrition", "yellow"

    if urgency == "green":
        actions.append("Counsel caregiver on home care and when to return immediately")
    return TriageResult(classification, urgency, reasons, actions)
