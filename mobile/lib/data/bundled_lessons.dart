import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'local_db.dart';

/// Lessons shipped inside the app, so Learn works before the first sync.
/// The files are copies of backend/seed/. A sync replaces them with the server's versions.
const bundledLessons = ['01_danger_signs', '02_fast_breathing'];

Future<void> loadBundledLessons(LocalDb db) async {
  final have = {for (final m in await db.modules()) m['slug']};
  for (final name in bundledLessons) {
    final d = jsonDecode(await rootBundle.loadString('assets/lessons/$name.json')) as Map<String, dynamic>;
    if (have.contains(d['slug'])) continue;
    await db.upsertModule({
      'slug': d['slug'],
      'title': d['title'],
      'language': d['language'],
      'version': d['version'],
      'content': {'lessons': d['lessons'], 'quiz': d['quiz']},
    });
  }
}
