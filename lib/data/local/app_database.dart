import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../models/form_question.dart';
import '../../services/database_key_service.dart';

class DatabaseMigrationException implements Exception {
  const DatabaseMigrationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AppDatabase {
  factory AppDatabase({
    DatabaseFactory? factory,
    String? path,
    DatabaseKeyService? keyService,
  }) => AppDatabase._(factory, path, keyService);

  AppDatabase._(this._factory, this._path, this._keyService);

  static final AppDatabase instance = AppDatabase();

  static const _schemaVersion = 3;
  static const _legacyFileName = 'syncleaf.db';
  static const _secureFileName = 'syncleaf_secure.db';
  static const _ownerUidTables = [
    'templates',
    'template_versions',
    'records',
    'record_drafts',
  ];
  static const _tables = [..._ownerUidTables, 'team_members', 'team_invites'];

  final DatabaseFactory? _factory;
  final String? _path;
  final DatabaseKeyService? _keyService;
  Database? _database;
  String? _ownerUid;
  String? _ownerDisplayName;

  bool get _usesSecureStorage => _factory == null;

  String? get ownerUid => _ownerUid;

  String? get ownerDisplayName => _ownerDisplayName;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _open();
    return _database!;
  }

  Future<Database> _open() async {
    if (!_usesSecureStorage) {
      final path =
          _path ?? p.join(await _factory!.getDatabasesPath(), _legacyFileName);
      return _factory!.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: _schemaVersion,
          onConfigure: _configure,
          onCreate: (db, version) => _createSchema(db, seed: true),
          onUpgrade: _upgradeSchema,
        ),
      );
    }

    final databasesPath = await getDatabasesPath();
    final securePath = p.join(databasesPath, _secureFileName);
    final legacyPath = p.join(databasesPath, _legacyFileName);
    final key = await (_keyService ?? DatabaseKeyService()).getOrCreateKey();
    await _prepareSecureDatabase(
      legacyPath: legacyPath,
      securePath: securePath,
      key: key,
    );

    return databaseFactory.openDatabase(
      securePath,
      options: SqlCipherOpenDatabaseOptions(
        version: _schemaVersion,
        password: key,
        onConfigure: _configure,
        onCreate: (db, version) => _createSchema(db, seed: true),
        onUpgrade: _upgradeSchema,
      ),
    );
  }

  Future<void> _configure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _createSchema(Database db, {required bool seed}) async {
    await db.execute('''
      CREATE TABLE templates (
        id TEXT PRIMARY KEY,
        owner_uid TEXT,
        name TEXT NOT NULL,
        current_version INTEGER NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL,
        deleted INTEGER NOT NULL DEFAULT 0,
        is_shared INTEGER NOT NULL DEFAULT 0,
        share_role TEXT,
        shared_owner_uid TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE template_versions (
        template_id TEXT NOT NULL,
        owner_uid TEXT,
        version INTEGER NOT NULL,
        questions_json TEXT NOT NULL,
        PRIMARY KEY (template_id, version),
        FOREIGN KEY (template_id) REFERENCES templates(id)
          ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE records (
        id TEXT PRIMARY KEY,
        template_id TEXT NOT NULL,
        owner_uid TEXT,
        template_version INTEGER NOT NULL,
        answers_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL,
        deleted INTEGER NOT NULL DEFAULT 0,
        author_uid TEXT,
        author_name TEXT,
        is_shared INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (template_id) REFERENCES templates(id)
          ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE record_drafts (
        template_id TEXT PRIMARY KEY,
        owner_uid TEXT,
        answers_json TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (template_id) REFERENCES templates(id)
          ON DELETE CASCADE
      )
    ''');
    await _createTeamTables(db);
    if (seed) await _seedPatientIntake(db);
  }

  Future<void> _createTeamTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS team_members (
        owner_uid TEXT NOT NULL,
        template_id TEXT NOT NULL,
        member_uid TEXT NOT NULL,
        display_name TEXT,
        role TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (owner_uid, template_id, member_uid),
        FOREIGN KEY (template_id) REFERENCES templates(id)
          ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS team_invites (
        owner_uid TEXT NOT NULL,
        template_id TEXT NOT NULL,
        code TEXT NOT NULL,
        expires_at TEXT,
        created_at TEXT NOT NULL,
        PRIMARY KEY (owner_uid, code),
        FOREIGN KEY (template_id) REFERENCES templates(id)
          ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      for (final table in _ownerUidTables) {
        await db.execute('ALTER TABLE $table ADD COLUMN owner_uid TEXT');
      }
    }
    if (oldVersion < 3) {
      await _upgradeToTeamSchema(db);
    }
  }

  Future<void> _upgradeToTeamSchema(Database db) async {
    await db.execute(
      'ALTER TABLE templates ADD COLUMN is_shared INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute('ALTER TABLE templates ADD COLUMN share_role TEXT');
    await db.execute('ALTER TABLE templates ADD COLUMN shared_owner_uid TEXT');
    await db.execute('ALTER TABLE records ADD COLUMN author_uid TEXT');
    await db.execute('ALTER TABLE records ADD COLUMN author_name TEXT');
    await db.execute(
      'ALTER TABLE records ADD COLUMN is_shared INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'UPDATE records SET author_uid = owner_uid WHERE author_uid IS NULL',
    );
    await _createTeamTables(db);
  }

  Future<void> _prepareSecureDatabase({
    required String legacyPath,
    required String securePath,
    required String key,
  }) async {
    final legacyExists = await _databaseFileExists(legacyPath);
    final secureExists = await _databaseFileExists(securePath);

    if (!legacyExists) {
      if (secureExists) return;
      await _createEmptySecureDatabase(securePath, key);
      return;
    }

    Database? legacy;
    try {
      legacy = await _openLegacyDatabase(legacyPath);
    } catch (_) {
      // If the old database cannot be opened, keep it untouched and only use
      // an encrypted database that already opens successfully.
      if (secureExists && await _canOpenSecureDatabase(securePath, key)) {
        return;
      }
      rethrow;
    }

    try {
      if (secureExists) {
        final verification = await _verifySecureDatabase(
          legacy,
          securePath,
          key,
        );
        if (verification == true) {
          await _deleteDatabaseFiles(legacyPath);
          return;
        }
        if (verification == null) {
          await _preserveUnreadableSecureDatabase(securePath);
        } else {
          final hasData = await _secureDatabaseHasData(securePath, key);
          if (!hasData ||
              await _secureDataIsSubsetOfLegacy(legacy, securePath, key)) {
            // Empty or partially copied encrypted data can be rebuilt from
            // the previous database without losing anything.
            await _deleteDatabaseFiles(securePath);
          } else {
            throw const DatabaseMigrationException(
              'The encrypted database and the previous database both contain '
              'data and could not be reconciled. No data was deleted.',
            );
          }
        }
      }

      await _copyLegacyToSecure(legacy, securePath, key);
      await _deleteDatabaseFiles(legacyPath);
    } finally {
      await legacy.close();
    }
  }

  Future<Database> _openLegacyDatabase(String path) {
    return databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
  }

  Future<Database> _openSecureDatabase(
    String path,
    String key, {
    required bool seed,
  }) {
    return databaseFactory.openDatabase(
      path,
      options: SqlCipherOpenDatabaseOptions(
        version: _schemaVersion,
        password: key,
        onConfigure: _configure,
        onCreate: (db, version) => _createSchema(db, seed: seed),
        onUpgrade: _upgradeSchema,
        singleInstance: false,
      ),
    );
  }

  Future<void> _createEmptySecureDatabase(String path, String key) async {
    final db = await _openSecureDatabase(path, key, seed: true);
    await db.close();
  }

  Future<bool> _canOpenSecureDatabase(String path, String key) async {
    Database? db;
    try {
      db = await _openSecureDatabase(path, key, seed: false);
      return true;
    } catch (_) {
      return false;
    } finally {
      await db?.close();
    }
  }

  /// Returns true when the encrypted database contains the same data as the
  /// previous database, false when it opens but does not match, and null when
  /// it cannot be opened at all.
  Future<bool?> _verifySecureDatabase(
    Database legacy,
    String securePath,
    String key,
  ) async {
    Database? secure;
    try {
      secure = await _openSecureDatabase(securePath, key, seed: false);
      return await _verifyMigration(legacy, secure);
    } catch (_) {
      return null;
    } finally {
      await secure?.close();
    }
  }

  Future<bool> _secureDatabaseHasData(String securePath, String key) async {
    Database? secure;
    try {
      secure = await _openSecureDatabase(securePath, key, seed: false);
      for (final table in _tables) {
        if (!await _tableExists(secure, table)) continue;
        final rows = await secure.rawQuery(
          'SELECT COUNT(*) AS count FROM $table',
        );
        final count = (rows.first['count'] as num?)?.toInt() ?? 0;
        if (count > 0) return true;
      }
      return false;
    } catch (_) {
      // An unreadable encrypted database is never treated as empty.
      return true;
    } finally {
      await secure?.close();
    }
  }

  Future<bool> _secureDataIsSubsetOfLegacy(
    Database legacy,
    String securePath,
    String key,
  ) async {
    Database? secure;
    try {
      secure = await _openSecureDatabase(securePath, key, seed: false);
      for (final table in _tables) {
        if (!await _tableExists(secure, table)) continue;
        if (!await _tableExists(legacy, table)) {
          final rows = await secure.rawQuery(
            'SELECT COUNT(*) AS count FROM $table',
          );
          final count = (rows.first['count'] as num?)?.toInt() ?? 0;
          if (count > 0) return false;
          continue;
        }

        final legacyColumns = await _tableColumns(legacy, table);
        final secureColumns = await _tableColumns(secure, table);
        final columns = legacyColumns
            .where(secureColumns.contains)
            .toList(growable: false);
        if (columns.isEmpty) return false;

        final legacyRows = await _tableRowSet(legacy, table, columns);
        final secureRows = await _tableRowSet(secure, table, columns);
        for (final row in secureRows) {
          if (!legacyRows.contains(row)) return false;
        }
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      await secure?.close();
    }
  }

  Future<void> _preserveUnreadableSecureDatabase(String securePath) async {
    final backupPath =
        '$securePath.corrupt-${DateTime.now().millisecondsSinceEpoch}';
    final file = File(securePath);
    if (await file.exists()) {
      try {
        await file.rename(backupPath);
      } on FileSystemException {
        throw const DatabaseMigrationException(
          'The encrypted database could not be opened and could not be moved '
          'aside. No data was deleted.',
        );
      }
    }
    for (final suffix in const ['-wal', '-shm', '-journal']) {
      final sidecar = File('$securePath$suffix');
      if (!await sidecar.exists()) continue;
      try {
        await sidecar.rename('$backupPath$suffix');
      } on FileSystemException {
        // Best effort: the main database is already preserved.
      }
    }
  }

  Future<void> _copyLegacyToSecure(
    Database legacy,
    String securePath,
    String key,
  ) async {
    Database? secure;
    try {
      secure = await _openSecureDatabase(securePath, key, seed: false);
      final target = secure;
      await target.transaction((transaction) async {
        for (final table in _tables) {
          if (!await _tableExists(legacy, table)) continue;
          final legacyColumns = await _tableColumns(legacy, table);
          final secureColumns = await _tableColumns(transaction, table);
          final columns = legacyColumns
              .where(secureColumns.contains)
              .toList(growable: false);
          if (columns.isEmpty) continue;

          final rows = await legacy.query(table, columns: columns);
          final batch = transaction.batch();
          for (final row in rows) {
            batch.insert(
              table,
              row,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          await batch.commit(noResult: true);
        }
      });

      if (!await _verifyMigration(legacy, target)) {
        throw const DatabaseMigrationException(
          'The encrypted database could not be verified. Your original data '
          'is still on this device.',
        );
      }
    } catch (_) {
      await secure?.close();
      secure = null;
      await _deleteDatabaseFiles(securePath);
      rethrow;
    } finally {
      await secure?.close();
    }
  }

  Future<bool> _verifyMigration(Database legacy, Database secure) async {
    for (final table in _tables) {
      if (!await _tableExists(legacy, table)) continue;
      if (!await _tableExists(secure, table)) return false;

      final legacyColumns = await _tableColumns(legacy, table);
      final secureColumns = await _tableColumns(secure, table);
      final columns = legacyColumns
          .where(secureColumns.contains)
          .toList(growable: false);
      if (columns.isEmpty) return false;

      final legacySignature = await _tableSignature(legacy, table, columns);
      final secureSignature = await _tableSignature(secure, table, columns);
      if (legacySignature != secureSignature) return false;
    }
    return true;
  }

  Future<bool> _tableExists(Database db, String table) async {
    final rows = await db.query(
      'sqlite_master',
      columns: const ['name'],
      where: 'type = ? AND name = ?',
      whereArgs: ['table', table],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<List<String>> _tableColumns(DatabaseExecutor db, String table) async {
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    return rows.map((row) => row['name'] as String).toList(growable: false);
  }

  Future<String> _tableSignature(
    Database db,
    String table,
    List<String> columns,
  ) async {
    final rows = await _tableRowSet(db, table, columns);
    final sorted = rows.toList()..sort();
    return sorted.join('\n');
  }

  Future<Set<String>> _tableRowSet(
    Database db,
    String table,
    List<String> columns,
  ) async {
    final orderedColumns = [...columns]..sort();
    final rows = await db.query(table, columns: orderedColumns);
    return rows.map((row) {
      final sorted = <String, Object?>{};
      for (final column in orderedColumns) {
        sorted[column] = row[column];
      }
      return jsonEncode(sorted);
    }).toSet();
  }

  Future<bool> _databaseFileExists(String path) => File(path).exists();

  Future<void> _deleteDatabaseFiles(String path) async {
    // Delete the main file first so an interrupted delete cannot leave an
    // incomplete plaintext database behind.
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      final file = File('$path$suffix');
      if (!await file.exists()) continue;
      try {
        await file.delete();
      } on FileSystemException {
        // The platform database plugin may already have removed the file.
      }
    }
  }

  Future<void> close() async {
    final db = _database;
    if (db == null) return;
    _database = null;
    await db.close();
  }

  Future<void> activateUser(String uid, {String? displayName}) async {
    if (uid.isEmpty) throw ArgumentError.value(uid, 'uid');
    final db = await database;
    await db.transaction((transaction) async {
      for (final table in _tables) {
        await transaction.update(table, {
          'owner_uid': uid,
        }, where: 'owner_uid IS NULL');
      }
      await transaction.update(
        'records',
        {'author_uid': uid},
        where: 'owner_uid = ? AND author_uid IS NULL',
        whereArgs: [uid],
      );
    });
    _ownerUid = uid;
    final name = displayName?.trim();
    _ownerDisplayName = name == null || name.isEmpty ? null : name;
  }

  Future<void> clearActiveUser() async {
    _ownerUid = null;
    _ownerDisplayName = null;
  }

  Future<void> _seedPatientIntake(Database db) async {
    const templateId = 'patient-intake';
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('templates', {
      'id': templateId,
      'name': 'Patient Intake',
      'current_version': 3,
      'updated_at': now,
      'sync_status': 'synced',
      'deleted': 0,
    });

    const questions = <FormQuestion>[
      FormQuestion(
        id: 'full_name',
        label: 'Full name',
        type: QuestionType.shortText,
        required: true,
      ),
      FormQuestion(
        id: 'age',
        label: 'Age',
        type: QuestionType.number,
        required: true,
        min: 0,
        max: 120,
      ),
      FormQuestion(
        id: 'symptoms',
        label: 'Symptoms',
        type: QuestionType.checkboxes,
        options: ['Fever', 'Cough', 'Headache'],
      ),
      FormQuestion(
        id: 'visit_date',
        label: 'Visit date',
        type: QuestionType.date,
      ),
    ];

    await db.insert('template_versions', {
      'template_id': templateId,
      'version': 3,
      'questions_json': jsonEncode(questions.map(_questionToMap).toList()),
    });

    // First launch seeds no record rows.
  }

  Map<String, Object?> _questionToMap(FormQuestion question) => {
    'id': question.id,
    'label': question.label,
    'type': question.type.name,
    'required': question.required,
    'options': question.options,
    if (question.min != null) 'min': question.min,
    if (question.max != null) 'max': question.max,
  };
}
