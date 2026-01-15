import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite store. Every record is written here first; the network is optional.
class LocalDb {
  LocalDb._(this.db);
  final Database db;

  static Future<LocalDb> open() async {
    final path = p.join(await getDatabasesPath(), 'hew_companion.db');
    final db = await openDatabase(path, version: 1, onCreate: (db, _) async {
      await db.execute('''CREATE TABLE visits(
        client_uuid TEXT PRIMARY KEY, payload TEXT NOT NULL, classification TEXT NOT NULL,
        urgency TEXT NOT NULL, updated_at TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0)''');
      await db.execute('''CREATE TABLE modules(
        slug TEXT PRIMARY KEY, version INTEGER NOT NULL, payload TEXT NOT NULL)''');
      await db.execute('''CREATE TABLE quiz_attempts(
        client_uuid TEXT PRIMARY KEY, payload TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0)''');
    });
    return LocalDb._(db);
  }

  Future<void> saveVisit(Map<String, dynamic> visit, String classification, String urgency) =>
      db.insert(
        'visits',
        {
          'client_uuid': visit['client_uuid'],
          'payload': jsonEncode(visit),
          'classification': classification,
          'urgency': urgency,
          'updated_at': visit['client_updated_at'],
          'synced': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<List<Map<String, Object?>>> recentVisits() =>
      db.query('visits', orderBy: 'updated_at DESC', limit: 100);

  Future<List<Map<String, dynamic>>> unsyncedVisits() async => (await db
          .query('visits', where: 'synced = 0'))
      .map((r) => jsonDecode(r['payload']! as String) as Map<String, dynamic>)
      .toList();

  Future<void> saveQuizAttempt(Map<String, dynamic> attempt) => db.insert(
      'quiz_attempts', {'client_uuid': attempt['client_uuid'], 'payload': jsonEncode(attempt), 'synced': 0},
      conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<Map<String, dynamic>>> unsyncedQuizAttempts() async => (await db
          .query('quiz_attempts', where: 'synced = 0'))
      .map((r) => jsonDecode(r['payload']! as String) as Map<String, dynamic>)
      .toList();

  Future<void> markSynced(List<String> uuids) async {
    if (uuids.isEmpty) return;
    final batch = db.batch();
    for (final id in uuids) {
      batch.update('visits', {'synced': 1}, where: 'client_uuid = ?', whereArgs: [id]);
      batch.update('quiz_attempts', {'synced': 1}, where: 'client_uuid = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  Future<int> pendingCount() async {
    final v = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM visits WHERE synced = 0')) ?? 0;
    final q = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM quiz_attempts WHERE synced = 0')) ?? 0;
    return v + q;
  }

  Future<void> upsertModule(Map<String, dynamic> m) => db.insert(
      'modules', {'slug': m['slug'], 'version': m['version'], 'payload': jsonEncode(m)},
      conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<Map<String, dynamic>>> modules() async => (await db.query('modules', orderBy: 'slug'))
      .map((r) => jsonDecode(r['payload']! as String) as Map<String, dynamic>)
      .toList();
}
