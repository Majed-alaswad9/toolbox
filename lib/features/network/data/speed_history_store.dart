import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/speed_test.dart';

/// Keeps the latest results on the device, in their own database so the
/// file history needs no migration.
@LazySingleton(as: SpeedHistory, dispose: closeSpeedHistory)
class SpeedHistoryStore implements SpeedHistory {
  SpeedHistoryStore(this._factory);
  final DatabaseFactory _factory;
  Future<Database>? _opening;

  Future<Database> get _database => _opening ??= _open();

  Future<Database> _open() async {
    try {
      final root = await _factory.getDatabasesPath();
      return await _factory.openDatabase(
        p.join(root, 'speed_tests.db'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) => db.execute('''
          CREATE TABLE speed_tests (
            id INTEGER PRIMARY KEY,
            ping_ms REAL NOT NULL CHECK(ping_ms >= 0),
            jitter_ms REAL NOT NULL CHECK(jitter_ms >= 0),
            download_bps REAL NOT NULL CHECK(download_bps >= 0),
            upload_bps REAL NOT NULL CHECK(upload_bps >= 0),
            bytes INTEGER NOT NULL CHECK(bytes >= 0),
            server TEXT,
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

  @override
  Future<void> record(SpeedResult result) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.insert('speed_tests', {
        'ping_ms': result.ping,
        'jitter_ms': result.jitter,
        'download_bps': result.download,
        'upload_bps': result.upload,
        'bytes': result.bytes,
        'server': result.server,
        'created_ms': result.created.millisecondsSinceEpoch,
      });
      await txn.delete(
        'speed_tests',
        where:
            'id NOT IN (SELECT id FROM speed_tests ORDER BY id DESC LIMIT ?)',
        whereArgs: [speedHistoryLimit],
      );
    });
  }

  @override
  Future<List<SpeedResult>> recent() async {
    final rows = await (await _database).query(
      'speed_tests',
      orderBy: 'id DESC',
      limit: speedHistoryLimit,
    );
    return [
      for (final row in rows)
        SpeedResult(
          ping: (row['ping_ms']! as num).toDouble(),
          jitter: (row['jitter_ms']! as num).toDouble(),
          download: (row['download_bps']! as num).toDouble(),
          upload: (row['upload_bps']! as num).toDouble(),
          bytes: row['bytes']! as int,
          server: row['server'] as String?,
          created: DateTime.fromMillisecondsSinceEpoch(
            row['created_ms']! as int,
            isUtc: true,
          ),
        ),
    ];
  }

  Future<void> close() async {
    final database = await _opening;
    _opening = null;
    await database?.close();
  }
}

/// Closes the database when the app's services are reset.
Future<void> closeSpeedHistory(SpeedHistory history) =>
    (history as SpeedHistoryStore).close();
