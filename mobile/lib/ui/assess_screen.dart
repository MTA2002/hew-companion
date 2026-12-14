import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../domain/triage.dart';
import '../main.dart';

const urgencyColors = {'red': Color(0xFFC62828), 'yellow': Color(0xFFF9A825), 'green': Color(0xFF2E7D32)};
const urgencyLabels = {'red': 'REFER URGENTLY', 'yellow': 'TREAT AT HEALTH POST', 'green': 'HOME CARE'};

class AssessScreen extends StatefulWidget {
  const AssessScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<AssessScreen> createState() => _AssessScreenState();
}

class _AssessScreenState extends State<AssessScreen> {
  Findings _f = Findings();
  final _age = TextEditingController();
  final _rr = TextEditingController();
  final _muac = TextEditingController();
  String _sex = 'F';
  TriageResult? _result;
  int? _resultAge; // age the shown result was computed for
  bool _saved = false;
  String? _explanation;
  bool _loadingExplanation = false;

  @override
  void dispose() {
    _age.dispose();
    _rr.dispose();
    _muac.dispose();
    super.dispose();
  }

  void _warn(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  /// Parses an optional number; returns false (and warns) if present but outside [min, max].
  bool _readOptional(TextEditingController c, int min, int max, String label, void Function(int?) set) {
    if (c.text.trim().isEmpty) {
      set(null);
      return true;
    }
    final v = int.tryParse(c.text.trim());
    if (v == null || v < min || v > max) {
      _warn('$label must be between $min and $max');
      return false;
    }
    set(v);
    return true;
  }

  void _classify() {
    final age = int.tryParse(_age.text.trim());
    if (age == null || age < 0 || age > 216) {
      _warn('Enter age in months (0-216)');
      return;
    }
    // Same limits as the server, so a saved visit can never block the sync queue.
    if (!_readOptional(_rr, 5, 150, 'Breaths per minute', (v) => _f.respiratoryRate = v)) return;
    if (!_readOptional(_muac, 60, 250, 'MUAC (mm)', (v) => _f.muacMm = v)) return;
    setState(() {
      _result = classifyChild(age, _f); // works fully offline
      _resultAge = age;
      _saved = false;
      _explanation = null;
    });
  }

  /// Any change to the inputs invalidates the shown result, so what is saved always matches the screen.
  void _changed(VoidCallback fn) => setState(() {
        fn();
        _result = null;
        _explanation = null;
      });

  /// Clears everything so one child's findings are never carried over to the next.
  void _reset() => setState(() {
        _f = Findings();
        _age.clear();
        _rr.clear();
        _muac.clear();
        _sex = 'F';
        _result = null;
        _explanation = null;
        _saved = false;
      });

  Future<void> _save() async {
    final r = _result;
    if (r == null) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await widget.services.db.saveVisit({
      'client_uuid': const Uuid().v4(),
      'age_months': _resultAge,
      'sex': _sex,
      'findings': _f.toJson(),
      'recorded_at': now,
      'client_updated_at': now,
    }, r.classification, r.urgency);
    if (!mounted) return;
    setState(() => _saved = true);
    _warn('Visit saved on phone. It will sync when online.');
  }

  Future<void> _explain() async {
    final api = widget.services.api;
    final asked = _result;
    if (api == null || asked == null) return;
    setState(() => _loadingExplanation = true);
    try {
      final res = await api.assess(_resultAge!, _f.toJson(), widget.services.language);
      // Drop the answer if the form changed while we were waiting.
      if (mounted && identical(_result, asked)) setState(() => _explanation = res['explanation'] as String);
    } catch (_) {
      if (mounted && identical(_result, asked)) {
        setState(() => _explanation = 'No explanation available right now. Use the steps above.');
      }
    } finally {
      if (mounted) setState(() => _loadingExplanation = false);
    }
  }

  Future<void> _countBreaths() async {
    final count = await showDialog<int>(context: context, builder: (_) => const BreathCounterDialog());
    if (count != null) _changed(() => _rr.text = '$count');
  }

  Widget _check(String label, bool value, void Function(bool) set) => CheckboxListTile(
        title: Text(label),
        value: value,
        onChanged: (v) => _changed(() => set(v ?? false)),
      );

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Sick child assessment (2-59 months)', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: TextField(
              controller: _age,
              onChanged: (_) => _changed(() {}),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Age (months)')),
        ),
        const SizedBox(width: 12),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'F', label: Text('Girl')), ButtonSegment(value: 'M', label: Text('Boy'))],
          selected: {_sex},
          onSelectionChanged: (s) => _changed(() => _sex = s.first),
        ),
      ]),
      const Divider(),
      Text('General danger signs', style: Theme.of(context).textTheme.titleMedium),
      _check('Not able to drink or breastfeed', _f.unableToDrink, (v) => _f.unableToDrink = v),
      _check('Vomits everything', _f.vomitsEverything, (v) => _f.vomitsEverything = v),
      _check('Convulsions', _f.convulsions, (v) => _f.convulsions = v),
      _check('Lethargic or unconscious', _f.lethargic, (v) => _f.lethargic = v),
      _check('Chest indrawing', _f.chestIndrawing, (v) => _f.chestIndrawing = v),
      const Divider(),
      _check('Cough or difficult breathing', _f.cough, (v) => _f.cough = v),
      Row(children: [
        Expanded(
          child: TextField(
              controller: _rr,
              onChanged: (_) => _changed(() {}),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Breaths per minute')),
        ),
        TextButton.icon(onPressed: _countBreaths, icon: const Icon(Icons.timer), label: const Text('Count')),
      ]),
      ListTile(
        title: const Text('Days of diarrhoea'),
        trailing: DropdownButton<int>(
          value: _f.diarrhoeaDays,
          items: [for (var d = 0; d <= 30; d++) DropdownMenuItem(value: d, child: Text('$d'))],
          onChanged: (v) => _changed(() => _f.diarrhoeaDays = v ?? 0),
        ),
      ),
      _check('Fever', _f.fever, (v) => _f.fever = v),
      if (_f.fever) ...[
        ListTile(
          title: const Text('Days of fever'),
          trailing: DropdownButton<int>(
            value: _f.feverDays,
            items: [for (var d = 0; d <= 30; d++) DropdownMenuItem(value: d, child: Text('$d'))],
            onChanged: (v) => _changed(() => _f.feverDays = v ?? 0),
          ),
        ),
        ListTile(
          title: const Text('Malaria RDT'),
          trailing: DropdownButton<String?>(
            value: _f.malariaRdt,
            items: const [
              DropdownMenuItem(value: null, child: Text('Not done')),
              DropdownMenuItem(value: 'positive', child: Text('Positive')),
              DropdownMenuItem(value: 'negative', child: Text('Negative')),
            ],
            onChanged: (v) => _changed(() => _f.malariaRdt = v),
          ),
        ),
      ],
      TextField(
          controller: _muac,
          onChanged: (_) => _changed(() {}),
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'MUAC (mm), children 6 months and older')),
      const SizedBox(height: 16),
      FilledButton(onPressed: _classify, child: const Text('Classify')),
      if (r != null) ...[
        const SizedBox(height: 16),
        Card(
          color: urgencyColors[r.urgency],
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white, fontSize: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(urgencyLabels[r.urgency]!, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Text(r.classification.replaceAll('_', ' ')),
                const SizedBox(height: 8),
                for (final x in r.reasons) Text('• $x'),
                const SizedBox(height: 8),
                const Text('Do now:', style: TextStyle(fontWeight: FontWeight.bold)),
                for (final x in r.actions) Text('• $x'),
              ]),
            ),
          ),
        ),
        Row(children: [
          Expanded(
            child: FilledButton.tonal(
                onPressed: _saved ? null : _save, child: Text(_saved ? 'Saved' : 'Save visit')),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              onPressed: widget.services.isConfigured && !_loadingExplanation ? _explain : null,
              child: Text(_loadingExplanation ? 'Asking...' : 'Explain for caregiver'),
            ),
          ),
        ]),
        if (_explanation != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_explanation!)),
        TextButton.icon(onPressed: _reset, icon: const Icon(Icons.refresh), label: const Text('New assessment')),
        const SizedBox(height: 8),
        const Text('Decision support only. Follow the national iCCM protocol and refer when in doubt.',
            style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12)),
      ],
    ]);
  }
}

/// 60-second timer with a tap counter so the HEW can count breaths without a watch.
class BreathCounterDialog extends StatefulWidget {
  const BreathCounterDialog({super.key});

  @override
  State<BreathCounterDialog> createState() => _BreathCounterDialogState();
}

class _BreathCounterDialogState extends State<BreathCounterDialog> {
  int _seconds = 60;
  int _count = 0;
  Timer? _timer;

  void _start() {
    _timer?.cancel();
    setState(() {
      _seconds = 60;
      _count = 0;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_seconds <= 1) {
        t.cancel();
        Navigator.of(context).pop(_count);
      } else {
        setState(() => _seconds--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final running = _timer?.isActive ?? false;
    return AlertDialog(
      title: Text(running ? '$_seconds s left' : 'Count breaths for 1 minute'),
      content: SizedBox(
        height: 160,
        child: Center(
          child: running
              ? ElevatedButton(
                  style: ElevatedButton.styleFrom(shape: const CircleBorder(), padding: const EdgeInsets.all(40)),
                  onPressed: () => setState(() => _count++),
                  child: Text('$_count', style: const TextStyle(fontSize: 36)),
                )
              : const Text('Press Start, then tap the circle for every breath.'),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        if (!running) FilledButton(onPressed: _start, child: const Text('Start')),
      ],
    );
  }
}
