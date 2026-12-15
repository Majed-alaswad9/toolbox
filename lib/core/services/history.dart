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
  }

  Future<List<HistoryEntry>> recent({int limit = 50, String? operation}) async {
    if (limit < 1) throw ArgumentError.value(limit, 'limit');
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
    final database = await _opening;
    _opening = null;
    await database?.close();
  }
}
