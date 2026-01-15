/// On-device port of backend/app/triage.py so classification works with no
/// network at all. The server re-runs the same rules on sync, and both sides
/// share the same test cases (see test/triage_test.dart).
///
/// DEMO ONLY: not a validated clinical protocol.
class Findings {
  bool unableToDrink = false;
  bool vomitsEverything = false;
  bool convulsions = false;
  bool lethargic = false;
  bool chestIndrawing = false;
  bool cough = false;
  int? respiratoryRate;
  int diarrhoeaDays = 0;
  bool fever = false;
  int feverDays = 0;
  String? malariaRdt; // 'positive' | 'negative' | null
  int? muacMm;

  Map<String, dynamic> toJson() => {
        'unable_to_drink_or_breastfeed': unableToDrink,
        'vomits_everything': vomitsEverything,
        'convulsions': convulsions,
        'lethargic_or_unconscious': lethargic,
        'chest_indrawing': chestIndrawing,
        'cough': cough,
        'respiratory_rate': respiratoryRate,
        'diarrhoea_days': diarrhoeaDays,
        'fever': fever,
        'fever_days': feverDays,
        'malaria_rdt': malariaRdt,
        'muac_mm': muacMm,
      };
}

class TriageResult {
  TriageResult(this.classification, this.urgency, this.reasons, this.actions);
  String classification;
  String urgency; // red | yellow | green
  final List<String> reasons;
  final List<String> actions;
}

int fastBreathingThreshold(int ageMonths) => ageMonths < 12 ? 50 : 40;

TriageResult classifyChild(int ageMonths, Findings f) {
  if (ageMonths < 2 || ageMonths > 59) {
    return TriageResult('out_of_scope', 'red',
        ['Child is outside the 2-59 month range covered by this protocol'],
        ['Refer to health centre for assessment']);
  }
  final danger = <String>[
    if (f.unableToDrink) 'Not able to drink or breastfeed',
    if (f.vomitsEverything) 'Vomits everything',
    if (f.convulsions) 'Convulsions',
    if (f.lethargic) 'Lethargic or unconscious',
    if (f.chestIndrawing) 'Chest indrawing',
  ];
  if (danger.isNotEmpty) {
    return TriageResult('severe_illness', 'red', danger, [
      'Give first dose of pre-referral treatment per national protocol',
      'Refer URGENTLY to health centre',
      'Keep the child warm during transfer',
    ]);
  }

  final r = TriageResult('no_danger_signs', 'green', [], []);
  final rr = f.respiratoryRate;
  if (f.cough && rr != null && rr >= fastBreathingThreshold(ageMonths)) {
    r.classification = 'pneumonia';
    r.urgency = 'yellow';
    r.reasons.add('Cough with fast breathing ($rr/min, threshold ${fastBreathingThreshold(ageMonths)})');
    r.actions.add('Treat with oral amoxicillin per national dosing chart; follow up in 3 days');
  }
  if (f.diarrhoeaDays >= 14) {
    r.classification = 'persistent_diarrhoea';
    r.urgency = 'red';
    r.reasons.add('Diarrhoea for 14 days or more');
    r.actions.add('Refer to health centre');
  } else if (f.diarrhoeaDays > 0) {
    if (r.urgency == 'green') {
      r.classification = 'diarrhoea';
      r.urgency = 'yellow';
    }
    r.reasons.add('Diarrhoea less than 14 days');
    r.actions.add('Give ORS and zinc; counsel on continued feeding');
  }
  if (f.fever) {
    if (f.malariaRdt == 'positive') {
      if (r.urgency != 'red') {
        r.classification = 'malaria';
        r.urgency = 'yellow';
      }
      r.reasons.add('Fever with positive malaria RDT');
      r.actions.add('Treat with first-line antimalarial per national guideline');
    } else if (f.malariaRdt == 'negative') {
      r.reasons.add('Fever with negative malaria RDT');
      r.actions.add('Malaria unlikely: look for other causes; follow up in 2 days if fever persists');
    } else if (f.malariaRdt == null) {
      r.reasons.add('Fever, malaria RDT not done');
      r.actions.add('Perform malaria RDT in malaria-risk areas');
    }
    if (f.feverDays >= 7) {
      r.classification = 'prolonged_fever';
      r.urgency = 'red';
      r.reasons.add('Fever for 7 days or more');
      r.actions.add('Refer to health centre');
    }
  }
  final muac = f.muacMm;
  if (muac != null && ageMonths >= 6) {
    if (muac < 115) {
      r.classification = 'severe_acute_malnutrition';
      r.urgency = 'red';
      r.reasons.add('MUAC $muac mm (< 115 mm)');
      r.actions.add('Refer for SAM management');
    } else if (muac < 125 && r.urgency != 'red') {
      r.reasons.add('MUAC $muac mm (115-124 mm, moderate)');
      r.actions.add('Enrol in supplementary feeding; counsel caregiver');
      if (r.urgency == 'green') {
        r.classification = 'moderate_acute_malnutrition';
        r.urgency = 'yellow';
      }
    }
  }
  if (r.urgency == 'green') {
    r.actions.add('Counsel caregiver on home care and when to return immediately');
  }
  return r;
}
