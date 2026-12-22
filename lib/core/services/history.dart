import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

typedef HistoryEntry = ({
  String operation,
  String output,
  int bytes,
  DateTime created,
});

@lazySingleton
class HistoryStore {
  HistoryStore(this._factory);
  final DatabaseFactory _factory;
  Future<Database>? _opening;
  final _changes = StreamController<void>.broadcast();

  /// Fires after an entry was added or removed.
  Stream<void> get changes => _changes.stream;

  Future<Database> get _database => _opening ??= _open();

  Future<Database> _open() async {
    try {
      final root = await _factory.getDatabasesPath();
      return await _factory.openDatabase(
        p.join(root, 'toolix.db'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) => db.execute('''
          CREATE TABLE history (
            id INTEGER PRIMARY KEY,
            operation TEXT NOT NULL,
            output TEXT NOT NULL UNIQUE,
            bytes INTEGER NOT NULL CHECK(bytes >= 0),
            created_ms INTEGER NOT NULL
          )
        '''),
        ),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<void> record(HistoryEntry entry) async {
    await (await _database).insert('history', {
      'operation': entry.operation,
      'output': entry.output,
      'bytes': entry.bytes,
      'created_ms': entry.created.millisecondsSinceEpoch,
    });
    _notify();
  }

  /// Forgets the entry of [output]. The file is the caller's to delete.
  Future<void> remove(String output) async {
    await (await _database).delete(
      'history',
      where: 'output = ?',
      whereArgs: [output],
    );
    _notify();
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Every entry, newest first.
  Future<List<HistoryEntry>> all() => _read();

  Future<List<HistoryEntry>> recent({int limit = 50, String? operation}) async {
    if (limit < 1) throw ArgumentError.value(limit, 'limit');
    return _read(limit: limit, operation: operation);
  }

  Future<List<HistoryEntry>> _read({int? limit, String? operation}) async {
    final rows = await (await _database).query(
      'history',
      where: operation == null ? null : 'operation = ?',
      whereArgs: operation == null ? null : [operation],
      orderBy: 'id DESC',
      limit: limit,
    );
    return rows
        .map(
          (row) => (
            operation: row['operation']! as String,
            output: row['output']! as String,
            bytes: row['bytes']! as int,
            created: DateTime.fromMillisecondsSinceEpoch(
              row['created_ms']! as int,
              isUtc: true,
            ),
          ),
        )
        .toList(growable: false);
  }

  @disposeMethod
  Future<void> close() async {
    await _changes.close();
    final database = await _opening;
    _opening = null;
    await database?.close();
  }
}
