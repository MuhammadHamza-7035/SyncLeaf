import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/models/form_record.dart';
import 'package:syncleaf/services/restore_service.dart';

const _uid = 'restore-test-user';

void main() {
  setUpAll(sqfliteFfiInit);

  test('restores every version and keeps question details', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeCloudReader(
        templates: [
          CloudTemplate(
            id: 'household',
            name: 'Household Survey',
            currentVersion: 2,
            updatedAt: '2026-11-22T10:15:30.000Z',
            deleted: false,
            versions: [
              CloudTemplateVersion(
                templateId: 'household',
                version: 1,
                questions: const [
                  FormQuestion(
                    id: 'symptoms',
                    label: 'Symptoms',
                    type: QuestionType.checkboxes,
                    options: ['Fever', 'Cough'],
                  ),
                  FormQuestion(
                    id: 'age',
                    label: 'Age',
                    type: QuestionType.number,
                    required: true,
                    min: 0,
                    max: 120,
                  ),
                ],
              ),
              CloudTemplateVersion(
                templateId: 'household',
                version: 2,
                questions: const [
                  FormQuestion(
                    id: 'visit_date',
                    label: 'Visit date',
                    type: QuestionType.date,
                  ),
                ],
              ),
            ],
          ),
        ],
        records: [
          CloudRecord(
            id: 'record-1',
            templateId: 'household',
            templateVersion: 2,
            answers: const {'age': 41},
            createdAt: '2026-11-21T08:00:00.000Z',
            updatedAt: '2026-11-21T09:30:00.000Z',
            deleted: false,
          ),
        ],
      );
      final service = CloudRestoreService(
        reader: reader,
        templateRepository: templates,
        recordRepository: records,
      );

      final report = await service.restore(_uid);

      expect(report.templates, 1);
      expect(report.records, 1);
      expect(report.skippedTemplates, 0);
      expect(report.skippedRecords, 0);
      expect(report.versionFallbacks, 0);

      expect(await templates.getVersions('household'), [1, 2]);
      final template = await templates.getTemplate('household');
      expect(template, isNotNull);
      expect(template!.name, 'Household Survey');
      expect(template.version, 2);

      final firstVersion = await templates.getQuestions('household', 1);
      expect(firstVersion, hasLength(2));
      final symptoms = firstVersion.firstWhere(
        (question) => question.id == 'symptoms',
      );
      expect(symptoms.type, QuestionType.checkboxes);
      expect(symptoms.required, isFalse);
      expect(symptoms.options, ['Fever', 'Cough']);
      final age = firstVersion.firstWhere((question) => question.id == 'age');
      expect(age.type, QuestionType.number);
      expect(age.required, isTrue);
      expect(age.min, 0);
      expect(age.max, 120);

      final record = await records.getRecord('household', 'record-1');
      expect(record, isNotNull);
      expect(record!.templateVersion, 2);
      expect(record.answers, {'age': 41});
      expect(record.syncStatus, SyncStatus.synced);
      expect(record.createdAt, DateTime.parse('2026-11-21T08:00:00.000Z'));

      final db = await database.database;
      final templateRow = (await db.query(
        'templates',
        where: 'id = ?',
        whereArgs: ['household'],
      )).single;
      expect(templateRow['updated_at'], '2026-11-22T10:15:30.000Z');
      expect(templateRow['sync_status'], 'synced');
      expect(templateRow['owner_uid'], _uid);

      final recordRow = (await db.query(
        'records',
        where: 'id = ?',
        whereArgs: ['record-1'],
      )).single;
      expect(recordRow['created_at'], '2026-11-21T08:00:00.000Z');
      expect(recordRow['updated_at'], '2026-11-21T09:30:00.000Z');
      expect(recordRow['sync_status'], 'synced');
      expect(recordRow['owner_uid'], _uid);

      // Restored rows are synced, so nothing is queued for upload again.
      expect(await templates.getSyncItems(), isEmpty);
      expect(await records.getSyncItems(), isEmpty);
    });
  });

  test('a pending local template wins over the cloud copy', () async {
    await _withDatabase((database, templates, records) async {
      await templates.createTemplate(
        id: 'household',
        name: 'Local draft',
        questions: const [
          FormQuestion(
            id: 'local_question',
            label: 'Local question',
            type: QuestionType.shortText,
          ),
        ],
      );
      final reader = _FakeCloudReader(
        templates: [
          CloudTemplate(
            id: 'household',
            name: 'Cloud copy',
            currentVersion: 2,
            updatedAt: '2026-11-22T10:15:30.000Z',
            deleted: false,
            versions: [
              CloudTemplateVersion(
                templateId: 'household',
                version: 2,
                questions: const [
                  FormQuestion(
                    id: 'cloud_question',
                    label: 'Cloud question',
                    type: QuestionType.longText,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final service = CloudRestoreService(
        reader: reader,
        templateRepository: templates,
        recordRepository: records,
      );

      final report = await service.restore(_uid);

      expect(report.templates, 0);
      expect(report.skippedTemplates, 1);
      final template = await templates.getTemplate('household');
      expect(template, isNotNull);
      expect(template!.name, 'Local draft');
      expect(template.version, 1);
      expect(template.questions.single.label, 'Local question');
      final syncItem = (await templates.getSyncItems()).single;
      expect(syncItem.status, SyncStatus.pending);
    });
  });

  test('an orphan record is skipped', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeCloudReader(
        records: [
          CloudRecord(
            id: 'orphan-record',
            templateId: 'missing-template',
            templateVersion: 1,
            answers: const {'full_name': 'Nobody'},
            createdAt: '2026-11-21T08:00:00.000Z',
            updatedAt: '2026-11-21T08:00:00.000Z',
            deleted: false,
          ),
        ],
      );
      final service = CloudRestoreService(
        reader: reader,
        templateRepository: templates,
        recordRepository: records,
      );

      final report = await service.restore(_uid);

      expect(report.templates, 0);
      expect(report.records, 0);
      expect(report.skippedRecords, 1);
      expect(
        await records.getRecord('missing-template', 'orphan-record'),
        isNull,
      );

      final db = await database.database;
      final rows = await db.rawQuery('SELECT COUNT(*) AS count FROM records');
      expect((rows.first['count'] as num).toInt(), 0);
    });
  });

  test('a missing current version document falls back', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeCloudReader(
        templates: [
          CloudTemplate(
            id: 'falls-back',
            name: 'Fallback Survey',
            currentVersion: 3,
            updatedAt: '2026-11-22T10:15:30.000Z',
            deleted: false,
            versions: [
              CloudTemplateVersion(
                templateId: 'falls-back',
                version: 1,
                questions: const [
                  FormQuestion(
                    id: 'one',
                    label: 'Version one question',
                    type: QuestionType.shortText,
                  ),
                ],
              ),
              CloudTemplateVersion(
                templateId: 'falls-back',
                version: 2,
                questions: const [
                  FormQuestion(
                    id: 'two',
                    label: 'Version two question',
                    type: QuestionType.shortText,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final service = CloudRestoreService(
        reader: reader,
        templateRepository: templates,
        recordRepository: records,
      );

      final report = await service.restore(_uid);

      expect(report.templates, 1);
      expect(report.versionFallbacks, 1);
      expect(await templates.getVersions('falls-back'), [1, 2]);
      final template = await templates.getTemplate('falls-back');
      expect(template, isNotNull);
      expect(template!.version, 2);
      expect(template.questions.single.label, 'Version two question');
    });
  });
}

Future<void> _withDatabase(
  Future<void> Function(
    AppDatabase database,
    TemplateRepository templates,
    RecordRepository records,
  )
  body,
) async {
  final directory = await Directory.systemTemp.createTemp('syncleaf_restore_');
  final database = AppDatabase(
    factory: databaseFactoryFfi,
    path: p.join(directory.path, 'restore.db'),
  );
  await database.activateUser(_uid);
  try {
    await body(
      database,
      TemplateRepository(database: database),
      RecordRepository(database: database),
    );
  } finally {
    await database.close();
    await directory.delete(recursive: true);
  }
}

class _FakeCloudReader implements CloudReader {
  _FakeCloudReader({this.templates = const [], this.records = const []});

  final List<CloudTemplate> templates;
  final List<CloudRecord> records;

  @override
  Future<List<CloudTemplate>> readTemplates(String uid) async => templates;

  @override
  Future<List<CloudRecord>> readRecords(String uid) async => records;
}
