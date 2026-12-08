import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class RecordRow {
  final String kind;
  final String id;
  final Map<String, dynamic> data;
  final int updatedAt;
  final bool deleted;

  RecordRow({required this.kind, required this.id, required this.data, required this.updatedAt, required this.deleted});

  Map<String, dynamic> toSyncJson() =>
      {'kind': kind, 'id': id, 'data': data, 'updated_at': updatedAt, 'deleted': deleted};
}

/// Offline-first saqlash: barcha yozuvlar bitta `records` jadvalida.
/// `dirty = 1` — serverga hali yuborilmagan o'zgarish.
class LocalDb {
  Database? _db;
  Database get db => _db!;

  Future<void> open() async {
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, 'hamyon.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE records(
            kind TEXT NOT NULL,
            id TEXT NOT NULL,
            data TEXT NOT NULL,
            updated_at INTEGER NOT NULL,
            deleted INTEGER NOT NULL DEFAULT 0,
            dirty INTEGER NOT NULL DEFAULT 1,
            PRIMARY KEY(kind, id)
          )''');
        await db.execute('CREATE INDEX idx_records_dirty ON records(dirty)');
      },
    );
  }

  RecordRow _row(Map<String, Object?> r) => RecordRow(
        kind: r['kind'] as String,
        id: r['id'] as String,
        data: (jsonDecode(r['data'] as String) as Map).cast<String, dynamic>(),
        updatedAt: r['updated_at'] as int,
        deleted: (r['deleted'] as int) == 1,
      );

  Future<List<RecordRow>> all() async {
    final rows = await db.query('records', where: 'deleted = 0');
    return rows.map(_row).toList();
  }

  Future<void> put(String kind, String id, Map<String, dynamic> data, int updatedAt,
      {bool deleted = false, bool dirty = true}) async {
    await db.insert(
      'records',
      {
        'kind': kind,
        'id': id,
        'data': jsonEncode(data),
        'updated_at': updatedAt,
        'deleted': deleted ? 1 : 0,
        'dirty': dirty ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int?> updatedAtOf(String kind, String id) async {
    final r = await db.query('records', columns: ['updated_at'], where: 'kind = ? AND id = ?', whereArgs: [kind, id]);
    return r.isEmpty ? null : r.first['updated_at'] as int;
  }

  Future<List<RecordRow>> dirty() async {
    final rows = await db.query('records', where: 'dirty = 1');
    return rows.map(_row).toList();
  }

  /// Yuborish paytida yozuv yana o'zgargan bo'lsa, u "dirty" bo'lib qoladi.
  Future<void> markClean(List<RecordRow> sent) async {
    final batch = db.batch();
    for (final r in sent) {
      batch.update('records', {'dirty': 0},
          where: 'kind = ? AND id = ? AND updated_at = ?', whereArgs: [r.kind, r.id, r.updatedAt]);
    }
    await batch.commit(noResult: true);
  }

  Future<void> wipe() async => db.delete('records');
}
