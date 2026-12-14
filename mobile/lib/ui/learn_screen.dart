import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../main.dart';

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  late final Future<List<Map<String, dynamic>>> _modules = widget.services.db.modules();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _modules,
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final mods = snap.data!;
        if (mods.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No lessons yet. Sync once with a connection to download lessons for offline use.',
                  textAlign: TextAlign.center),
            ),
          );
        }
        return ListView(children: [
          for (final m in mods)
            ListTile(
              leading: const Icon(Icons.menu_book),
              title: Text(m['title'] as String),
              subtitle: Text('${(m['content']['lessons'] as List).length} short lessons + quiz'),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => ModuleScreen(module: m, services: widget.services))),
            ),
        ]);
      },
    );
  }
}

class ModuleScreen extends StatefulWidget {
  const ModuleScreen({super.key, required this.module, required this.services});
  final Map<String, dynamic> module;
  final AppServices services;

  @override
  State<ModuleScreen> createState() => _ModuleScreenState();
}

class _ModuleScreenState extends State<ModuleScreen> {
  int _page = 0;
  final Map<int, int> _answers = {};

  List get _lessons => widget.module['content']['lessons'] as List;
  List get _quiz => widget.module['content']['quiz'] as List;

  Future<void> _finish() async {
    var score = 0;
    for (var i = 0; i < _quiz.length; i++) {
      if (_answers[i] == _quiz[i]['answer']) score++;
    }
    await widget.services.db.saveQuizAttempt({
      'client_uuid': const Uuid().v4(),
      'module_slug': widget.module['slug'],
      'score': score,
      'max_score': _quiz.length,
      'completed_at': DateTime.now().toUtc().toIso8601String(),
    });
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Score: $score / ${_quiz.length}'),
        content: const Text('Your result is saved and will be shared with your supervisor at next sync.'),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final inQuiz = _page >= _lessons.length;
    return Scaffold(
      appBar: AppBar(title: Text(widget.module['title'] as String)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: inQuiz
            ? ListView(children: [
                for (var i = 0; i < _quiz.length; i++) ...[
                  Text(_quiz[i]['q'] as String, style: Theme.of(context).textTheme.titleMedium),
                  for (var j = 0; j < (_quiz[i]['options'] as List).length; j++)
                    ListTile(
                      leading: Icon(_answers[i] == j ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                      title: Text(_quiz[i]['options'][j] as String),
                      onTap: () => setState(() => _answers[i] = j),
                    ),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _answers.length == _quiz.length ? _finish : null,
                  child: const Text('Submit answers'),
                ),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Lesson ${_page + 1} of ${_lessons.length}'),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_lessons[_page]['title'] as String, style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 12),
                      Text(_lessons[_page]['body'] as String, style: const TextStyle(fontSize: 18)),
                    ]),
                  ),
                ),
                FilledButton(
                  onPressed: () => setState(() => _page++),
                  child: Text(_page == _lessons.length - 1 ? 'Start quiz' : 'Next'),
                ),
              ]),
      ),
    );
  }
}
