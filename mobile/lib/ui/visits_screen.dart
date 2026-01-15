import 'package:flutter/material.dart';

import '../main.dart';
import 'assess_screen.dart' show urgencyColors;

class VisitsScreen extends StatefulWidget {
  const VisitsScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends State<VisitsScreen> {
  late Future<(List<Map<String, Object?>>, int)> _data = _load();
  bool _syncing = false;

  Future<(List<Map<String, Object?>>, int)> _load() async =>
      (await widget.services.db.recentVisits(), await widget.services.db.pendingCount());

  Future<void> _sync() async {
    final sync = widget.services.sync;
    if (sync == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Set server and token in Settings')));
      return;
    }
    setState(() => _syncing = true);
    final report = await sync.run();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _data = _load();
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(report.error ?? 'Synced ${report.pushed} records, ${report.modulesUpdated} lessons updated')));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _data,
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final (visits, pending) = snap.data!;
        return Column(children: [
          ListTile(
            title: Text('$pending record(s) waiting to sync'),
            subtitle: const Text('Data is safe on the phone until it reaches the server.'),
            trailing: FilledButton.icon(
              onPressed: _syncing ? null : _sync,
              icon: const Icon(Icons.sync),
              label: Text(_syncing ? 'Syncing' : 'Sync'),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              itemCount: visits.length,
              itemBuilder: (_, i) {
                final v = visits[i];
                return ListTile(
                  leading: CircleAvatar(backgroundColor: urgencyColors[v['urgency']]),
                  title: Text((v['classification'] as String).replaceAll('_', ' ')),
                  subtitle: Text(v['updated_at'] as String),
                  trailing: Icon(v['synced'] == 1 ? Icons.cloud_done : Icons.cloud_upload_outlined),
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}
