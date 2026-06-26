import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:typed_data';

class UserModel {
  final int? id;
  final String name;
  final Uint8List fingerprintBlob;
  final String imagePath;

  UserModel({this.id, required this.name, required this.fingerprintBlob, required this.imagePath});

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'fingerprint_blob': fingerprintBlob,
    'image_path': imagePath,
  };

  factory UserModel.fromMap(Map<String, dynamic> map) => UserModel(
    id: map['id'],
    name: map['name'],
    fingerprintBlob: map['fingerprint_blob'],
    imagePath: map['image_path'] ?? '',
  );
}

class IdentificationLog {
  final int? id;
  final String queriedImagePath;
  final bool isMatch;
  final String resultMessage;
  final String? matchedName;
  final String? matchedImagePath;
  final DateTime timestamp;

  IdentificationLog({
    this.id,
    required this.queriedImagePath,
    required this.isMatch,
    required this.resultMessage,
    this.matchedName,
    this.matchedImagePath,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'queried_image_path': queriedImagePath,
    'is_match': isMatch ? 1 : 0,
    'result_message': resultMessage,
    'matched_name': matchedName,
    'matched_image_path': matchedImagePath,
    'timestamp': timestamp.toIso8601String(),
  };

  factory IdentificationLog.fromMap(Map<String, dynamic> map) => IdentificationLog(
    id: map['id'],
    queriedImagePath: map['queried_image_path'] ?? '',
    isMatch: map['is_match'] == 1,
    resultMessage: map['result_message'] ?? '',
    matchedName: map['matched_name'],
    matchedImagePath: map['matched_image_path'],
    timestamp: DateTime.parse(map['timestamp']),
  );
}

class FingerprintDatabase {
  static final FingerprintDatabase instance = FingerprintDatabase._init();
  static Database? _database;

  FingerprintDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('fingerprints.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(
      path,
      version: 4,
      onCreate: _createDB,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 4) {
          await db.execute('DROP TABLE IF EXISTS users');
          await _createDB(db, newVersion);
        }
      }
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        fingerprint_blob BLOB NOT NULL,
        image_path TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE identification_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        queried_image_path TEXT NOT NULL,
        is_match INTEGER NOT NULL,
        result_message TEXT NOT NULL,
        matched_name TEXT,
        matched_image_path TEXT,
        timestamp TEXT NOT NULL
      )
    ''');
  }

  // ── User CRUD ──────────────────────────────────────────────
  Future<int> create(UserModel user) async {
    final db = await instance.database;
    return await db.insert('users', user.toMap());
  }

  Future<List<UserModel>> readAllUsers() async {
    final db = await instance.database;
    final result = await db.query('users');
    return result.map((json) => UserModel.fromMap(json)).toList();
  }

  Future<int> update(UserModel user) async {
    final db = await instance.database;
    return db.update('users', user.toMap(), where: 'id = ?', whereArgs: [user.id]);
  }

  Future<int> delete(int id) async {
    final db = await instance.database;
    return await db.delete('users', where: 'id = ?', whereArgs: [id]);
  }

  // ── Identification Log CRUD ─────────────────────────────────
  Future<int> insertLog(IdentificationLog log) async {
    final db = await instance.database;
    return await db.insert('identification_log', log.toMap());
  }

  Future<List<IdentificationLog>> readAllLogs() async {
    final db = await instance.database;
    final result = await db.query('identification_log', orderBy: 'timestamp DESC');
    return result.map((json) => IdentificationLog.fromMap(json)).toList();
  }

  Future<int> deleteLog(int id) async {
    final db = await instance.database;
    return await db.delete('identification_log', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> clearAllLogs() async {
    final db = await instance.database;
    return await db.delete('identification_log');
  }
}
