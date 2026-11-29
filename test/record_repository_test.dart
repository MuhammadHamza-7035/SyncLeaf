import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/models/form_record.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late AppDatabase database;
  late RecordRepository repository;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('syncleaf_records_');
    database = AppDatabase(
      factory: databaseFactoryFfi,
      path: p.join(directory.path, 'records.db'),
    );
    await database.activateUser('record-test-user');
    repository = RecordRepository(database: database);
  });

  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  test('draft can be restored and is cleared when saved as a record', () async {
    const answers = <String, Object?>{
      'full_name': 'Mina R.',
      'age': '34',
      'symptoms': ['Fever'],
    };
    await repository.saveDraft('patient-intake', answers);

    expect(await repository.getDraft('patient-intake'), answers);

    await repository.createRecord(
      id: 'draft-record',
      templateId: 'patient-intake',
      templateVersion: 3,
      answers: answers,
    );

    expect(await repository.getDraft('patient-intake'), isNull);
    expect(
      await repository.getRecord('patient-intake', 'draft-record'),
      isNotNull,
    );
  });

  test('records are newest first and pending when created', () async {
    await repository.createRecord(
      id: 'older-record',
      templateId: 'patient-intake',
      templateVersion: 3,
      answers: const {'full_name': 'Older'},
    );
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await repository.createRecord(
      id: 'newer-record',
      templateId: 'patient-intake',
      templateVersion: 3,
      answers: const {'full_name': 'Newer'},
    );

    final records = await repository.getRecords('patient-intake');
    expect(records.map((record) => record.id), [
      'newer-record',
      'older-record',
    ]);
    expect(records.first.syncStatus, SyncStatus.pending);
  });

  test(
    'edit retains record version and delete is a pending soft delete',
    () async {
      final db = await database.database;
      await db.insert('template_versions', {
        'template_id': 'patient-intake',
        'owner_uid': 'record-test-user',
        'version': 2,
        'questions_json': jsonEncode([
          {
            'id': 'legacy_name',
            'label': 'Legacy name',
            'type': 'shortText',
            'required': true,
            'options': [],
          },
        ]),
      });
      await repository.createRecord(
        id: 'legacy-record',
        templateId: 'patient-intake',
        templateVersion: 2,
        answers: const {'legacy_name': 'Amina'},
      );

      final updated = await repository.updateRecord(
        templateId: 'patient-intake',
        recordId: 'legacy-record',
        answers: const {'legacy_name': 'Amina K.'},
      );
      expect(updated.templateVersion, 2);
      expect(updated.syncStatus, SyncStatus.pending);

      final details = await repository.getRecordDetails(
        'patient-intake',
        'legacy-record',
      );
      expect(details?.questions.single.label, 'Legacy name');

      await repository.deleteRecord('patient-intake', 'legacy-record');
      expect(
        await repository.getRecord('patient-intake', 'legacy-record'),
        isNull,
      );
      expect(await repository.getRecords('patient-intake'), isEmpty);

      final deletedRow = await db.query(
        'records',
        columns: const ['deleted', 'sync_status'],
        where: 'id = ?',
        whereArgs: const ['legacy-record'],
      );
      expect(deletedRow.single['deleted'], 1);
      expect(deletedRow.single['sync_status'], 'pending');
    },
  );
}
