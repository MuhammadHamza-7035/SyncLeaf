import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/models/form_record.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late AppDatabase database;
  late TemplateRepository templates;
  late RecordRepository records;

  const questions = [
    FormQuestion(
      id: 'full_name',
      label: 'Full name',
      type: QuestionType.shortText,
      required: true,
    ),
  ];

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('syncleaf_manage_');
    database = AppDatabase(
      factory: databaseFactoryFfi,
      path: p.join(directory.path, 'manage.db'),
    );
    await database.activateUser('manage-test-user');
    templates = TemplateRepository(database: database);
    records = RecordRepository(database: database);
  });

  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  test('rename requires a trimmed unique name and keeps the version', () async {
    final first = await templates.createTemplate(
      id: 'first-template',
      name: 'First template',
      questions: questions,
    );
    await templates.createTemplate(
      id: 'second-template',
      name: 'Second template',
      questions: questions,
    );

    final renamed = await templates.renameTemplate(
      id: first.id,
      name: '  First renamed  ',
    );
    expect(renamed, isNotNull);
    expect(renamed!.name, 'First renamed');
    expect(renamed.version, first.version);

    await records.createRecord(
      id: 'first-record',
      templateId: first.id,
      templateVersion: first.version,
      answers: const {'full_name': 'Amina'},
    );
    final saved = await templates.saveTemplate(
      id: first.id,
      name: 'Renamed again',
      questions: questions,
    );
    expect(saved.version, first.version);

    await expectLater(
      templates.renameTemplate(id: first.id, name: '   '),
      throwsA(isA<TemplateNameException>()),
    );
    await expectLater(
      templates.renameTemplate(id: first.id, name: 'second template'),
      throwsA(isA<TemplateNameException>()),
    );
    await expectLater(
      templates.renameTemplate(id: first.id, name: 'SECOND TEMPLATE'),
      throwsA(isA<TemplateNameException>()),
    );
    await expectLater(
      templates.createTemplate(
        id: 'third-template',
        name: 'Second template',
        questions: questions,
      ),
      throwsA(isA<TemplateNameException>()),
    );

    final sameName = await templates.renameTemplate(
      id: first.id,
      name: 'RENAMED AGAIN',
    );
    expect(sameName?.name, 'RENAMED AGAIN');
  });

  test(
    'deleting a template soft deletes its records and clears its draft',
    () async {
      final template = await templates.createTemplate(
        id: 'cascade-template',
        name: 'Cascade template',
        questions: questions,
      );
      await records.createRecord(
        id: 'cascade-record-1',
        templateId: template.id,
        templateVersion: template.version,
        answers: const {'full_name': 'One'},
      );
      await records.createRecord(
        id: 'cascade-record-2',
        templateId: template.id,
        templateVersion: template.version,
        answers: const {'full_name': 'Two'},
      );
      await records.saveDraft(template.id, const {'full_name': 'Draft'});

      expect(await templates.deleteTemplate(template.id), isTrue);

      expect(await templates.getTemplate(template.id), isNull);
      expect(
        (await templates.getTemplates()).where(
          (item) => item.id == template.id,
        ),
        isEmpty,
      );
      expect(await records.getRecords(template.id), isEmpty);
      expect(await records.getRecord(template.id, 'cascade-record-1'), isNull);
      expect(await records.getDraft(template.id), isNull);

      final db = await database.database;
      final templateRow = (await db.query(
        'templates',
        where: 'id = ?',
        whereArgs: [template.id],
      )).single;
      expect(templateRow['deleted'], 1);
      expect(templateRow['sync_status'], SyncStatus.pending.name);

      final recordRows = await db.query(
        'records',
        where: 'template_id = ?',
        whereArgs: [template.id],
      );
      expect(recordRows, hasLength(2));
      for (final row in recordRows) {
        expect(row['deleted'], 1);
        expect(row['sync_status'], SyncStatus.pending.name);
      }
      expect(
        await db.query(
          'record_drafts',
          where: 'template_id = ?',
          whereArgs: [template.id],
        ),
        isEmpty,
      );

      final deletedSyncItem = (await templates.getSyncItems()).singleWhere(
        (item) => item.id == template.id,
      );
      expect(deletedSyncItem.deleted, isTrue);
      expect(deletedSyncItem.status, SyncStatus.pending);
    },
  );

  test('rename and delete stay pending until they upload', () async {
    final template = await templates.createTemplate(
      id: 'pending-template',
      name: 'Pending template',
      questions: questions,
    );

    var item = (await templates.getSyncItems(includeAll: true))
        .singleWhere((entry) => entry.id == template.id);
    expect(item.status, SyncStatus.pending);
    expect(item.deleted, isFalse);

    await templates.setSyncStatus(
      template.id,
      SyncStatus.synced,
      expectedUpdatedAt: item.updatedAt,
    );

    await templates.renameTemplate(id: template.id, name: 'Pending renamed');
    item = (await templates.getSyncItems(includeAll: true))
        .singleWhere((entry) => entry.id == template.id);
    expect(item.status, SyncStatus.pending);
    expect(item.deleted, isFalse);

    await templates.setSyncStatus(
      template.id,
      SyncStatus.synced,
      expectedUpdatedAt: item.updatedAt,
    );

    await templates.deleteTemplate(template.id);
    item = (await templates.getSyncItems(includeAll: true))
        .singleWhere((entry) => entry.id == template.id);
    expect(item.status, SyncStatus.pending);
    expect(item.deleted, isTrue);
  });
}
