import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';

const _questions = [
  FormQuestion(
    id: 'full_name',
    label: 'Full name',
    type: QuestionType.shortText,
    required: true,
  ),
];

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'a version 2 database migrates with every template, version and record',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'syncleaf_team_migrate_',
      );
      final databasePath = p.join(directory.path, 'migrate.db');
      final now = DateTime.utc(2026, 11, 20, 10).toIso8601String();

      final legacy = await databaseFactoryFfi.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 2,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: (db, version) => _createVersionTwoSchema(db),
        ),
      );
      try {
        await _insertVersionTwoData(legacy, now);
      } finally {
        await legacy.close();
      }

      final database = AppDatabase(
        factory: databaseFactoryFfi,
        path: databasePath,
      );
      try {
        await database.activateUser('migrate-user', displayName: 'Mira Mwangi');
        final templates = TemplateRepository(database: database);
        final records = RecordRepository(database: database);

        final loaded = await templates.getTemplates();
        expect(loaded.map((template) => template.id).toSet(), {
          'personal-one',
          'personal-two',
          'unowned-template',
        });
        for (final template in loaded) {
          expect(template.isShared, isFalse);
          expect(template.shareRole, isNull);
          expect(template.sharedOwnerUid, isNull);
        }

        final first = await templates.getTemplate('personal-one');
        expect(first, isNotNull);
        expect(first!.name, 'Personal One');
        expect(first.version, 2);
        expect(first.questions.single.label, 'Second version question');

        expect(await templates.getVersions('personal-one'), [1, 2]);
        expect(await templates.getVersions('personal-two'), [1]);
        expect(
          (await templates.getQuestions('personal-one', 1)).single.label,
          'First version question',
        );
        expect(
          (await templates.getQuestions('personal-two', 1)).single.label,
          'Only version question',
        );

        final firstRecords = await records.getRecords('personal-one');
        expect(firstRecords, hasLength(1));
        final restored = firstRecords.single;
        expect(restored.id, 'record-one');
        expect(restored.templateVersion, 2);
        expect(restored.answers['full_name'], 'Amina');
        expect(restored.authorUid, 'migrate-user');
        expect(restored.authorName, isNull);
        expect(restored.isShared, isFalse);

        final db = await database.database;
        final templateRows = await db.query('templates', orderBy: 'id ASC');
        expect(templateRows, hasLength(3));
        expect(templateRows.every((row) => row['is_shared'] == 0), isTrue);

        final versionRows = await db.query(
          'template_versions',
          orderBy: 'template_id ASC, version ASC',
        );
        expect(versionRows, hasLength(4));

        final recordRows = await db.query('records', orderBy: 'id ASC');
        expect(recordRows, hasLength(3));
        expect(
          recordRows.firstWhere((row) => row['id'] == 'record-one')['deleted'],
          0,
        );
        expect(
          recordRows.firstWhere((row) => row['id'] == 'record-two')['deleted'],
          1,
        );
        expect(
          recordRows.firstWhere(
            (row) => row['id'] == 'record-two',
          )['answers_json'],
          jsonEncode({'full_name': 'Deleted record'}),
        );
        for (final row in recordRows) {
          expect(row['author_uid'], 'migrate-user');
          expect(row['author_name'], isNull);
          expect(row['is_shared'], 0);
        }

        final templateColumns = await db.rawQuery(
          'PRAGMA table_info(templates)',
        );
        expect(
          templateColumns.map((column) => column['name']),
          containsAll(['is_shared', 'share_role', 'shared_owner_uid']),
        );
        final recordColumns = await db.rawQuery('PRAGMA table_info(records)');
        expect(
          recordColumns.map((column) => column['name']),
          containsAll(['author_uid', 'author_name', 'is_shared']),
        );
        expect(await _tableExists(db, 'team_members'), isTrue);
        expect(await _tableExists(db, 'team_invites'), isTrue);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );

  group('repository permissions', () {
    late Directory directory;
    late AppDatabase database;
    late TemplateRepository templates;
    late RecordRepository records;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('syncleaf_team_');
      database = AppDatabase(
        factory: databaseFactoryFfi,
        path: p.join(directory.path, 'team.db'),
      );
      templates = TemplateRepository(database: database);
      records = RecordRepository(database: database);
    });

    tearDown(() async {
      await database.close();
      await directory.delete(recursive: true);
    });

    test('personal templates and records keep their old behaviour', () async {
      await database.activateUser('personal-user', displayName: 'Pat Personal');

      final template = await templates.createTemplate(
        id: 'personal-template',
        name: 'Personal template',
        questions: _questions,
      );
      expect(template.isShared, isFalse);

      final renamed = await templates.renameTemplate(
        id: template.id,
        name: 'Personal renamed',
      );
      expect(renamed?.name, 'Personal renamed');
      final saved = await templates.saveTemplate(
        id: template.id,
        name: 'Personal saved',
        questions: _questions,
      );
      expect(saved.name, 'Personal saved');

      final record = await records.createRecord(
        id: 'personal-record',
        templateId: template.id,
        templateVersion: saved.version,
        answers: const {'full_name': 'Pat'},
      );
      expect(record.authorUid, 'personal-user');
      expect(record.authorName, 'Pat Personal');
      expect(record.isShared, isFalse);

      final updated = await records.updateRecord(
        templateId: template.id,
        recordId: record.id,
        answers: const {'full_name': 'Pat Updated'},
      );
      expect(updated.answers['full_name'], 'Pat Updated');

      await records.deleteRecord(template.id, record.id);
      expect(await records.getRecord(template.id, record.id), isNull);
      expect(await templates.deleteTemplate(template.id), isTrue);
      expect(await templates.getTemplate(template.id), isNull);
    });

    test(
      'a lead can change the template, edit own records and delete any record',
      () async {
        await database.activateUser('lead-user', displayName: 'Lee Lead');

        final template = await templates.createTemplate(
          id: 'lead-template',
          name: 'Lead template',
          questions: _questions,
        );
        final beforeShare = await records.createRecord(
          id: 'before-share',
          templateId: template.id,
          templateVersion: template.version,
          answers: const {'full_name': 'Before share'},
        );
        expect(beforeShare.isShared, isFalse);

        await templates.setTemplateShared(template.id, 'lead', 'lead-user');

        final marked = await records.getRecord(template.id, beforeShare.id);
        expect(marked?.isShared, isTrue);
        expect(marked?.authorUid, 'lead-user');

        final shared = await templates.getTemplate(template.id);
        expect(shared, isNotNull);
        expect(shared!.isShared, isTrue);
        expect(shared.shareRole, 'lead');
        expect(shared.sharedOwnerUid, 'lead-user');

        expect(
          (await templates.renameTemplate(
            id: template.id,
            name: 'Lead renamed',
          ))?.name,
          'Lead renamed',
        );
        expect(
          (await templates.saveTemplate(
            id: template.id,
            name: 'Lead saved',
            questions: _questions,
          )).name,
          'Lead saved',
        );

        final own = await records.createRecord(
          id: 'lead-record',
          templateId: template.id,
          templateVersion: shared.version,
          answers: const {'full_name': 'Lee'},
        );
        expect(own.isShared, isTrue);
        expect(own.authorUid, 'lead-user');
        expect(own.authorName, 'Lee Lead');
        await records.updateRecord(
          templateId: template.id,
          recordId: own.id,
          answers: const {'full_name': 'Lee Updated'},
        );

        final other = await records.createRecord(
          id: 'member-record',
          templateId: template.id,
          templateVersion: shared.version,
          answers: const {'full_name': 'Mo'},
        );
        final db = await database.database;
        await db.update(
          'records',
          {'author_uid': 'member-user', 'author_name': 'Mo Member'},
          where: 'id = ?',
          whereArgs: [other.id],
        );

        await expectLater(
          records.updateRecord(
            templateId: template.id,
            recordId: other.id,
            answers: const {'full_name': 'Changed by lead'},
          ),
          throwsA(isA<PermissionDeniedException>()),
        );
        await records.deleteRecord(template.id, other.id);
        expect(await records.getRecord(template.id, other.id), isNull);

        expect(await templates.deleteTemplate(template.id), isTrue);
      },
    );

    test(
      'a member can edit own records but cannot change the template',
      () async {
        await database.activateUser('member-user', displayName: 'Mo Member');

        final template = await templates.createTemplate(
          id: 'member-template',
          name: 'Member template',
          questions: _questions,
        );
        await templates.setTemplateShared(template.id, 'member', 'lead-user');

        final shared = await templates.getTemplate(template.id);
        expect(shared, isNotNull);
        expect(shared!.isShared, isTrue);
        expect(shared.shareRole, 'member');
        expect(shared.sharedOwnerUid, 'lead-user');

        await expectLater(
          templates.renameTemplate(id: template.id, name: 'Member renamed'),
          throwsA(isA<PermissionDeniedException>()),
        );
        await expectLater(
          templates.saveTemplate(
            id: template.id,
            name: 'Member saved',
            questions: _questions,
          ),
          throwsA(isA<PermissionDeniedException>()),
        );
        await expectLater(
          templates.deleteTemplate(template.id),
          throwsA(isA<PermissionDeniedException>()),
        );

        final own = await records.createRecord(
          id: 'own-member-record',
          templateId: template.id,
          templateVersion: shared.version,
          answers: const {'full_name': 'Mo'},
        );
        expect(own.isShared, isTrue);
        expect(own.authorUid, 'member-user');
        expect(own.authorName, 'Mo Member');
        await records.updateRecord(
          templateId: template.id,
          recordId: own.id,
          answers: const {'full_name': 'Mo Updated'},
        );

        final other = await records.createRecord(
          id: 'other-member-record',
          templateId: template.id,
          templateVersion: shared.version,
          answers: const {'full_name': 'Other'},
        );
        final db = await database.database;
        await db.update(
          'records',
          {'author_uid': 'another-member', 'author_name': 'Another'},
          where: 'id = ?',
          whereArgs: [other.id],
        );

        await expectLater(
          records.updateRecord(
            templateId: template.id,
            recordId: other.id,
            answers: const {'full_name': 'Changed'},
          ),
          throwsA(isA<PermissionDeniedException>()),
        );
        await expectLater(
          records.deleteRecord(template.id, other.id),
          throwsA(isA<PermissionDeniedException>()),
        );

        await records.deleteRecord(template.id, own.id);
        expect(await records.getRecord(template.id, own.id), isNull);
      },
    );
  });
}

Future<void> _createVersionTwoSchema(Database db) async {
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
      FOREIGN KEY (template_id) REFERENCES templates(id) ON DELETE CASCADE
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
      FOREIGN KEY (template_id) REFERENCES templates(id) ON DELETE CASCADE
    )
  ''');
  await db.execute('''
    CREATE TABLE record_drafts (
      template_id TEXT PRIMARY KEY,
      owner_uid TEXT,
      answers_json TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      FOREIGN KEY (template_id) REFERENCES templates(id) ON DELETE CASCADE
    )
  ''');
}

Future<void> _insertVersionTwoData(Database db, String now) async {
  for (final template in [
    {
      'id': 'personal-one',
      'owner_uid': 'migrate-user',
      'name': 'Personal One',
      'current_version': 2,
      'updated_at': now,
      'sync_status': 'synced',
      'deleted': 0,
    },
    {
      'id': 'personal-two',
      'owner_uid': 'migrate-user',
      'name': 'Personal Two',
      'current_version': 1,
      'updated_at': now,
      'sync_status': 'pending',
      'deleted': 0,
    },
    {
      'id': 'unowned-template',
      'owner_uid': null,
      'name': 'Unowned Template',
      'current_version': 1,
      'updated_at': now,
      'sync_status': 'pending',
      'deleted': 0,
    },
  ]) {
    await db.insert('templates', template);
  }

  for (final version in [
    {
      'template_id': 'personal-one',
      'owner_uid': 'migrate-user',
      'version': 1,
      'questions_json': jsonEncode([
        {
          'id': 'full_name',
          'label': 'First version question',
          'type': 'shortText',
          'required': true,
          'options': <String>[],
        },
      ]),
    },
    {
      'template_id': 'personal-one',
      'owner_uid': 'migrate-user',
      'version': 2,
      'questions_json': jsonEncode([
        {
          'id': 'full_name',
          'label': 'Second version question',
          'type': 'shortText',
          'required': true,
          'options': <String>[],
        },
      ]),
    },
    {
      'template_id': 'personal-two',
      'owner_uid': 'migrate-user',
      'version': 1,
      'questions_json': jsonEncode([
        {
          'id': 'full_name',
          'label': 'Only version question',
          'type': 'shortText',
          'required': true,
          'options': <String>[],
        },
      ]),
    },
    {
      'template_id': 'unowned-template',
      'owner_uid': null,
      'version': 1,
      'questions_json': jsonEncode([
        {
          'id': 'full_name',
          'label': 'Unowned question',
          'type': 'shortText',
          'required': false,
          'options': <String>[],
        },
      ]),
    },
  ]) {
    await db.insert('template_versions', version);
  }

  for (final record in [
    {
      'id': 'record-one',
      'template_id': 'personal-one',
      'owner_uid': 'migrate-user',
      'template_version': 2,
      'answers_json': jsonEncode({'full_name': 'Amina'}),
      'created_at': now,
      'updated_at': now,
      'sync_status': 'synced',
      'deleted': 0,
    },
    {
      'id': 'record-two',
      'template_id': 'personal-one',
      'owner_uid': 'migrate-user',
      'template_version': 2,
      'answers_json': jsonEncode({'full_name': 'Deleted record'}),
      'created_at': now,
      'updated_at': now,
      'sync_status': 'pending',
      'deleted': 1,
    },
    {
      'id': 'record-three',
      'template_id': 'unowned-template',
      'owner_uid': null,
      'template_version': 1,
      'answers_json': jsonEncode({'full_name': 'Unowned'}),
      'created_at': now,
      'updated_at': now,
      'sync_status': 'pending',
      'deleted': 0,
    },
  ]) {
    await db.insert('records', record);
  }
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
