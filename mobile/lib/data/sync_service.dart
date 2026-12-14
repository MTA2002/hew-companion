import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'local_db.dart';

class SyncReport {
  SyncReport(this.pushed, this.modulesUpdated, this.error);
  final int pushed;
  final int modulesUpdated;
  final String? error;
}

/// Push queued records, then pull new learning content. Safe to call repeatedly:
/// the server de-duplicates by client UUID, so an interrupted sync can simply be retried.
class SyncService {
  SyncService(this.db, this.api);
  final LocalDb db;
  final ApiClient api;
  static const lastSyncKey = 'last_sync_server_time';
  static const _batchSize = 50; // keeps each upload small enough for a weak connection

  Future<SyncReport> run() async {
    try {
      final visits = await db.unsyncedVisits();
      final quiz = await db.unsyncedQuizAttempts();
      var pushed = 0;
      for (var i = 0; i < visits.length || i < quiz.length; i += _batchSize) {
        final res = await api.push(
            visits.skip(i).take(_batchSize).toList(), quiz.skip(i).take(_batchSize).toList());
        final done = [
          ...(res['accepted'] as List).cast<String>(),
          ...(res['skipped_stale'] as List).cast<String>(), // server already has a newer copy
        ];
        await db.markSynced(done);
        pushed += done.length;
      }
      final prefs = await SharedPreferences.getInstance();
      final pulled = await api.pull(prefs.getString(lastSyncKey));
      final modules = (pulled['modules'] as List).cast<Map<String, dynamic>>();
      for (final m in modules) {
        await db.upsertModule(m);
      }
      await prefs.setString(lastSyncKey, pulled['server_time'] as String);
      return SyncReport(pushed, modules.length, null);
    } catch (e) {
      return SyncReport(0, 0, 'Sync failed, data is kept on the phone and will retry: $e');
    }
  }
}
