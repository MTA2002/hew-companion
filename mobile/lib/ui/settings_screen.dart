import 'package:flutter/material.dart';

import '../data/sync_service.dart';
import '../main.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _url = TextEditingController(text: widget.services.serverUrl);
  late final _token = TextEditingController(text: widget.services.deviceToken);
  late String _lang = widget.services.language;

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final url = _url.text.trim();
    final uri = Uri.tryParse(url);
    if (url.isNotEmpty && (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Server URL must start with https://')));
      return;
    }
    final p = widget.services.prefs;
    // A different server or account must send all its lessons again, not just recent changes.
    if (url != widget.services.serverUrl || _token.text.trim() != widget.services.deviceToken) {
      await p.remove(SyncService.lastSyncKey);
    }
    await p.setString('server_url', url);
    await p.setString('device_token', _token.text.trim());
    await p.setString('language', _lang);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved')));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(controller: _url, decoration: const InputDecoration(labelText: 'Server URL (https://...)')),
      TextField(controller: _token, decoration: const InputDecoration(labelText: 'Device token from supervisor')),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        value: _lang,
        decoration: const InputDecoration(labelText: 'Explanation language'),
        items: const [
          DropdownMenuItem(value: 'am', child: Text('Amharic')),
          DropdownMenuItem(value: 'om', child: Text('Afaan Oromo')),
          DropdownMenuItem(value: 'ti', child: Text('Tigrinya')),
          DropdownMenuItem(value: 'en', child: Text('English')),
        ],
        onChanged: (v) => setState(() => _lang = v ?? 'am'),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ]);
  }
}
