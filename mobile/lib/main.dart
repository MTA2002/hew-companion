import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/api_client.dart';
import 'data/local_db.dart';
import 'data/sync_service.dart';
import 'ui/assess_screen.dart';
import 'ui/learn_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/visits_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await LocalDb.open();
  final prefs = await SharedPreferences.getInstance();
  runApp(HewCompanionApp(services: AppServices(db, prefs)));
}

/// Small service locator passed down the tree; keeps the demo free of extra state packages.
class AppServices {
  AppServices(this.db, this.prefs);
  final LocalDb db;
  final SharedPreferences prefs;

  String get serverUrl => prefs.getString('server_url') ?? '';
  String get deviceToken => prefs.getString('device_token') ?? '';
  String get language => prefs.getString('language') ?? 'am';
  bool get isConfigured => serverUrl.isNotEmpty && deviceToken.isNotEmpty;

  ApiClient? get api => isConfigured ? ApiClient(baseUrl: serverUrl, deviceToken: deviceToken) : null;
  SyncService? get sync => api == null ? null : SyncService(db, api!);
}

class HewCompanionApp extends StatelessWidget {
  const HewCompanionApp({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HEW Companion',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF00695C),
        useMaterial3: true,
        // Large tap targets and text for outdoor use on low-end phones.
        visualDensity: VisualDensity.standard,
        textTheme: Typography.material2021().black.apply(fontSizeFactor: 1.1),
      ),
      home: HomeShell(services: services),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.services});
  final AppServices services;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.services;
    final pages = [
      AssessScreen(services: s),
      VisitsScreen(services: s),
      LearnScreen(services: s),
      SettingsScreen(services: s),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.medical_services_outlined), label: 'Assess'),
          NavigationDestination(icon: Icon(Icons.sync), label: 'Visits'),
          NavigationDestination(icon: Icon(Icons.school_outlined), label: 'Learn'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
        ],
      ),
    );
  }
}
