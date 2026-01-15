import pytest

from app.triage import classify_child, fast_breathing_threshold


@pytest.mark.parametrize("age,expected", [(2, 50), (11, 50), (12, 40), (59, 40)])
def test_fast_breathing_thresholds(age, expected):
    assert fast_breathing_threshold(age) == expected


def test_danger_sign_is_urgent_referral():
    r = classify_child(24, {"convulsions": True, "cough": True, "respiratory_rate": 30})
    assert (r.classification, r.urgency) == ("severe_illness", "red")


def test_pneumonia_uses_age_specific_cut_off():
    assert classify_child(6, {"cough": True, "respiratory_rate": 46}).classification == "no_danger_signs"
    assert classify_child(24, {"cough": True, "respiratory_rate": 46}).classification == "pneumonia"


def test_persistent_diarrhoea_overrides_pneumonia():
    r = classify_child(30, {"cough": True, "respiratory_rate": 50, "diarrhoea_days": 15})
    assert r.urgency == "red"


def test_sam_by_muac():
    assert classify_child(18, {"muac_mm": 110}).classification == "severe_acute_malnutrition"
    assert classify_child(18, {"muac_mm": 120}).classification == "moderate_acute_malnutrition"


def test_out_of_age_range_is_referred():
    assert classify_child(1, {}).urgency == "red"


def test_fever_rdt_negative_has_follow_up_action():
    r = classify_child(24, {"fever": True, "malaria_rdt": "negative"})
    assert r.urgency == "green" and any("other causes" in a for a in r.actions)
