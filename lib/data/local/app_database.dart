import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../models/form_question.dart';

class AppDatabase {
  AppDatabase({DatabaseFactory? factory, this._path})
    : _factory = factory ?? databaseFactory;

  static final AppDatabase instance = AppDatabase();
  final DatabaseFactory _factory;
  final String? _path;
  Database? _database;
  String? _ownerUid;

  String? get ownerUid => _ownerUid;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _open();
    return _database!;
  }

  Future<Database> _open() async {
    final path =
        _path ?? p.join(await _factory.getDatabasesPath(), 'syncleaf.db');
    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await db.execute('''
          CREATE TABLE templates (
            id TEXT PRIMARY KEY,
            owner_uid TEXT,
            name TEXT NOT NULL,
            current_version INTEGER NOT NULL,
            updated_at TEXT NOT NULL,
            sync_status TEXT NOT NULL,
            deleted INTEGER NOT NULL DEFAULT 0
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
          await _seedPatientIntake(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            for (final table in const [
              'templates',
              'template_versions',
              'records',
              'record_drafts',
            ]) {
              await db.execute('ALTER TABLE $table ADD COLUMN owner_uid TEXT');
            }
          }
        },
      ),
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db == null) return;
    _database = null;
    await db.close();
  }

  Future<void> activateUser(String uid) async {
    if (uid.isEmpty) throw ArgumentError.value(uid, 'uid');
    final db = await database;
    await db.transaction((transaction) async {
      for (final table in const [
        'templates',
        'template_versions',
        'records',
        'record_drafts',
      ]) {
        await transaction.update(table, {
          'owner_uid': uid,
        }, where: 'owner_uid IS NULL');
      }
    });
    _ownerUid = uid;
  }

  Future<void> clearActiveUser() async {
    _ownerUid = null;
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
