import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/monitor.dart';

/// Keeps the latest session summaries in their own database.
@LazySingleton(as: MonitorHistory, dispose: closeMonitorHistory)
class MonitorHistoryStore implements MonitorHistory {
  MonitorHistoryStore(this._factory);
  final DatabaseFactory _factory;
  Future<Database>? _opening;

  Future<Database> get _database => _opening ??= _open();

  Future<Database> _open() async {
    try {
      final root = await _factory.getDatabasesPath();
      return await _factory.openDatabase(
        p.join(root, 'connection_monitor.db'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) => db.execute('''
          CREATE TABLE sessions (
            id INTEGER PRIMARY KEY,
            started_ms INTEGER NOT NULL,
            duration_ms INTEGER NOT NULL CHECK(duration_ms >= 0),
            uptime REAL CHECK(uptime BETWEEN 0 AND 1),
            outages INTEGER NOT NULL CHECK(outages >= 0),
            longest_ms INTEGER,
            latency_us INTEGER,
            loss REAL CHECK(loss BETWEEN 0 AND 1),
            probes INTEGER NOT NULL CHECK(probes >= 0),
            changes INTEGER NOT NULL CHECK(changes >= 0)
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
  Future<void> record(MonitorSummary summary) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.insert('sessions', {
        'started_ms': summary.started.millisecondsSinceEpoch,
        'duration_ms': summary.duration.inMilliseconds,
        'uptime': summary.uptime,
        'outages': summary.outages,
        'longest_ms': summary.longest?.inMilliseconds,
        'latency_us': summary.latency?.inMicroseconds,
        'loss': summary.loss,
        'probes': summary.probes,
        'changes': summary.changes,
      });
      await txn.delete(
        'sessions',
        where: 'id NOT IN (SELECT id FROM sessions ORDER BY id DESC LIMIT ?)',
        whereArgs: [monitorHistoryLimit],
      );
    });
  }

  @override
  Future<List<MonitorSummary>> recent() async {
    final rows = await (await _database).query(
      'sessions',
      orderBy: 'id DESC',
      limit: monitorHistoryLimit,
    );
    Duration? duration(Object? value, Duration Function(int) make) =>
        value == null ? null : make(value as int);
    return [
      for (final row in rows)
        MonitorSummary(
          started: DateTime.fromMillisecondsSinceEpoch(
            row['started_ms']! as int,
          ),
          duration: Duration(milliseconds: row['duration_ms']! as int),
          uptime: (row['uptime'] as num?)?.toDouble(),
          outages: row['outages']! as int,
          longest: duration(
            row['longest_ms'],
            (v) => Duration(milliseconds: v),
          ),
          latency: duration(
            row['latency_us'],
            (v) => Duration(microseconds: v),
          ),
          loss: (row['loss'] as num?)?.toDouble(),
          probes: row['probes']! as int,
          changes: row['changes']! as int,
        ),
    ];
  }

  @override
  Future<void> clear() async => (await _database).delete('sessions');

  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) await (await opening).close();
  }
}

Future<void> closeMonitorHistory(MonitorHistory history) =>
    (history as MonitorHistoryStore).close();
