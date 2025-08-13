import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/entity.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'entities.db');
    return await openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE entities(
        id INTEGER PRIMARY KEY,
        title TEXT NOT NULL,
        lat REAL NOT NULL,
        lon REAL NOT NULL,
        image TEXT,
        lastUpdated INTEGER NOT NULL,
        isOfflineCreated INTEGER DEFAULT 0,
        needsSync INTEGER DEFAULT 0
      )
    ''');
  }

  // Insert or update entity
  Future<void> insertOrUpdateEntity(
    Entity entity, {
    bool isOffline = false,
  }) async {
    final db = await database;
    await db.insert('entities', {
      'id': entity.id,
      'title': entity.title,
      'lat': entity.lat,
      'lon': entity.lon,
      'image': entity.image,
      'lastUpdated': DateTime.now().millisecondsSinceEpoch,
      'isOfflineCreated': isOffline ? 1 : 0,
      'needsSync': isOffline ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Insert multiple entities from API
  Future<void> insertEntities(List<Entity> entities) async {
    final db = await database;
    final batch = db.batch();

    for (final entity in entities) {
      batch.insert('entities', {
        'id': entity.id,
        'title': entity.title,
        'lat': entity.lat,
        'lon': entity.lon,
        'image': entity.image,
        'lastUpdated': DateTime.now().millisecondsSinceEpoch,
        'isOfflineCreated': 0,
        'needsSync': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    await batch.commit(noResult: true);
  }

  // Get all entities
  Future<List<Entity>> getEntities() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('entities');

    return List.generate(maps.length, (i) {
      return Entity(
        id: maps[i]['id'],
        title: maps[i]['title'],
        lat: maps[i]['lat'],
        lon: maps[i]['lon'],
        image: maps[i]['image'] ?? '',
      );
    });
  }

  // Get entities that need sync
  Future<List<Entity>> getEntitiesNeedingSync() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'entities',
      where: 'needsSync = 1',
    );

    return List.generate(maps.length, (i) {
      return Entity(
        id: maps[i]['id'],
        title: maps[i]['title'],
        lat: maps[i]['lat'],
        lon: maps[i]['lon'],
        image: maps[i]['image'] ?? '',
      );
    });
  }

  // Mark entity as synced
  Future<void> markEntitySynced(int id) async {
    final db = await database;
    await db.update(
      'entities',
      {'needsSync': 0, 'isOfflineCreated': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Delete entity
  Future<void> deleteEntity(int id) async {
    final db = await database;
    await db.delete('entities', where: 'id = ?', whereArgs: [id]);
  }

  // Clear all entities
  Future<void> clearEntities() async {
    final db = await database;
    await db.delete('entities');
  }

  // Get entities within a radius
  Future<List<Entity>> getEntitiesNearby(
    double lat,
    double lon,
    double radiusKm,
  ) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT * FROM entities 
      WHERE ABS(lat - ?) <= ? AND ABS(lon - ?) <= ?
    ''',
      [lat, radiusKm / 111.0, lon, radiusKm / (111.0 * cos(lat * pi / 180))],
    );

    return List.generate(maps.length, (i) {
      return Entity(
        id: maps[i]['id'],
        title: maps[i]['title'],
        lat: maps[i]['lat'],
        lon: maps[i]['lon'],
        image: maps[i]['image'] ?? '',
      );
    });
  }

  // Check if data is stale (older than 1 hour)
  Future<bool> isDataStale() async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT MAX(lastUpdated) as lastUpdate FROM entities
    ''');

    if (result.isEmpty || result.first['lastUpdate'] == null) return true;

    final lastUpdate = DateTime.fromMillisecondsSinceEpoch(
      result.first['lastUpdate'] as int,
    );
    final now = DateTime.now();

    return now.difference(lastUpdate).inHours > 1;
  }

  // Get database size info
  Future<Map<String, dynamic>> getDatabaseInfo() async {
    final db = await database;
    final entityCount =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM entities'),
        ) ??
        0;

    final pendingSync =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM entities WHERE needsSync = 1',
          ),
        ) ??
        0;

    return {
      'totalEntities': entityCount,
      'pendingSync': pendingSync,
      'lastUpdate': await _getLastUpdateTime(),
    };
  }

  Future<DateTime?> _getLastUpdateTime() async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT MAX(lastUpdated) as lastUpdate FROM entities
    ''');

    if (result.isNotEmpty && result.first['lastUpdate'] != null) {
      return DateTime.fromMillisecondsSinceEpoch(
        result.first['lastUpdate'] as int,
      );
    }
    return null;
  }
}
