import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/diagnosis.dart';

/// SQLite storage for diagnoses.
///
/// Schema history
///   v1 (app 1.0): id, imagePath, disease, confidence, latitude, longitude,
///                 timestamp, notes.
///   v2: + detections (JSON), imageWidth, imageHeight, modelId, modelSha,
///         inferenceMs, appVersion. Rows migrated from v1 get
///         modelId = 'legacy_v0' (they come from the old 4-class model).
class DatabaseService {
  DatabaseService({DatabaseFactory? factory, String? path}) : _factory = factory, _path = path;

  static final DatabaseService instance = DatabaseService();

  static const int schemaVersion = 2;
  static const String table = 'diagnoses';

  final DatabaseFactory? _factory;
  final String? _path;
  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    final path = _path ?? p.join(await factory.getDatabasesPath(), 'decafia.db');
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: (db, version) => createSchema(db),
        onUpgrade: (db, from, to) => upgradeSchema(db, from, to),
      ),
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// Creates the current schema on a fresh install.
  static Future<void> createSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE $table (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        imagePath TEXT NOT NULL,
        disease TEXT NOT NULL,
        confidence REAL NOT NULL,
        latitude REAL,
        longitude REAL,
        timestamp TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        detections TEXT NOT NULL DEFAULT '[]',
        imageWidth INTEGER,
        imageHeight INTEGER,
        modelId TEXT NOT NULL DEFAULT '$kLegacyModelId',
        modelSha TEXT,
        inferenceMs INTEGER,
        appVersion TEXT
      )
    ''');
  }

  /// Migrates an existing database. Every step keeps existing rows.
  static Future<void> upgradeSchema(DatabaseExecutor db, int from, int to) async {
    if (from < 2) {
      // SQLite fills the NOT NULL DEFAULT columns for existing rows, so every
      // v1 row becomes modelId 'legacy_v0' with an empty detection list.
      for (final column in const [
        "detections TEXT NOT NULL DEFAULT '[]'",
        'imageWidth INTEGER',
        'imageHeight INTEGER',
        "modelId TEXT NOT NULL DEFAULT '$kLegacyModelId'",
        'modelSha TEXT',
        'inferenceMs INTEGER',
        'appVersion TEXT',
      ]) {
        await db.execute('ALTER TABLE $table ADD COLUMN $column');
      }
    }
  }

  Future<int> insertDiagnosis(Diagnosis d) async {
    final db = await database;
    final map = d.toMap()..remove('id');
    return db.insert(table, map);
  }

  /// Re-inserts a row with its original id (undo of a delete).
  Future<void> restoreDiagnosis(Diagnosis d) async {
    final db = await database;
    await db.insert(table, d.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Diagnosis>> getAllDiagnoses() async {
    final db = await database;
    final rows = await db.query(table, orderBy: 'timestamp DESC, id DESC');
    return rows.map(Diagnosis.fromMap).toList();
  }

  Future<Diagnosis?> getDiagnosis(int id) async {
    final db = await database;
    final rows = await db.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Diagnosis.fromMap(rows.first);
  }

  Future<int> deleteDiagnosis(int id) async {
    final db = await database;
    return db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> updateNotes(int id, String notes) async {
    final db = await database;
    return db.update(table, {'notes': notes}, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> updateLocation(int id, double latitude, double longitude) async {
    final db = await database;
    return db.update(table, {'latitude': latitude, 'longitude': longitude}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearAll() async {
    final db = await database;
    await db.delete(table);
  }

  Future<int> countFallbackCoordinateRows() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM $table '
      'WHERE ABS(latitude - ?) < 0.0001 AND ABS(longitude - ?) < 0.0001',
      [kLegacyFallbackLat, kLegacyFallbackLon],
    );
    return (rows.first['cnt'] as int?) ?? 0;
  }
}
