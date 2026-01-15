import 'package:flutter_test/flutter_test.dart';
import 'package:hew_companion/domain/triage.dart';

// Mirrors backend/tests/test_triage.py so device and server rules stay in step.
void main() {
  test('fast breathing thresholds', () {
    expect(fastBreathingThreshold(2), 50);
    expect(fastBreathingThreshold(11), 50);
    expect(fastBreathingThreshold(12), 40);
  });

  test('danger sign means urgent referral', () {
    final r = classifyChild(24, Findings()..convulsions = true);
    expect(r.classification, 'severe_illness');
    expect(r.urgency, 'red');
  });

  test('pneumonia uses age-specific cut-off', () {
    expect(classifyChild(6, Findings()..cough = true..respiratoryRate = 46).classification, 'no_danger_signs');
    expect(classifyChild(24, Findings()..cough = true..respiratoryRate = 46).classification, 'pneumonia');
  });

  test('persistent diarrhoea is red', () {
    final f = Findings()
      ..cough = true
      ..respiratoryRate = 50
      ..diarrhoeaDays = 15;
    expect(classifyChild(30, f).urgency, 'red');
  });

  test('malnutrition by MUAC', () {
    expect(classifyChild(18, Findings()..muacMm = 110).classification, 'severe_acute_malnutrition');
    expect(classifyChild(18, Findings()..muacMm = 120).classification, 'moderate_acute_malnutrition');
  });

  test('negative RDT gives a follow-up action', () {
    final r = classifyChild(24, Findings()
      ..fever = true
      ..malariaRdt = 'negative');
    expect(r.urgency, 'green');
    expect(r.actions.any((a) => a.contains('other causes')), isTrue);
  });

  test('outside age range is referred', () {
    expect(classifyChild(1, Findings()).urgency, 'red');
  });
}
