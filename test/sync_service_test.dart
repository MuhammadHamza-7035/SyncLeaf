import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/models/form_record.dart';
import 'package:syncleaf/services/sync_service.dart';

const _uid = 'active-user';
const _leadUid = 'lead-user';
const _otherUid = 'other-member';

const _questions = [
  FormQuestion(
    id: 'full_name',
    label: 'Full name',
    type: QuestionType.shortText,
    required: true,
  ),
];

const _extendedQuestions = [
  ..._questions,
  FormQuestion(id: 'age', label: 'Age', type: QuestionType.number),
];

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'personal templates and records keep their users/{uid} routes',
    () async {
      await _withDatabase((database, templates, records) async {
        await templates.createTemplate(
          id: 'personal-template',
          name: 'Personal template',
          questions: _questions,
        );
        await records.createRecord(
          id: 'personal-record',
          templateId: 'personal-template',
          templateVersion: 1,
          answers: const {'full_name': 'Amina'},
        );
        final writer = _FakeSyncWriter();
        final service = _service(writer, templates, records);

        final report = await service.uploadPending(_uid);

        expect(report.attempted, 2);
        expect(report.succeeded, 2);
        expect(report.failed, 0);
        expect(writer.deletes, isEmpty);
        expect(
          writer.writes.any(
            (write) => write.path.startsWith('shared_templates/'),
          ),
          isFalse,
        );

        final templateWrite = writer.writeFor(
          'users/$_uid/templates/personal-template',
        );
        expect(templateWrite.isUpdate, isFalse);
        expect(templateWrite.data['currentVersion'], 1);
        expect(templateWrite.data['updatedAt'], isA<String>());
        expect(
          writer.writes.any(
            (write) =>
                write.path ==
                'users/$_uid/templates/personal-template/versions/1',
          ),
          isTrue,
        );

        final recordWrite = writer.writeFor(
          'users/$_uid/records/personal-record',
        );
        expect(recordWrite.data['templateId'], 'personal-template');
        expect(recordWrite.data['answers'], {'full_name': 'Amina'});
        expect(recordWrite.data['updatedAt'], isA<String>());
        expect(recordWrite.data['updatedAt'], isNot(serverTimestamp));
      });
    },
  );

  test(
    'the lead uploads the shared template, every version and shared records',
    () async {
      await _withDatabase((database, templates, records) async {
        await templates.createTemplate(
          id: 'lead-team',
          name: 'Lead team',
          questions: _questions,
        );
        await records.createRecord(
          id: 'lead-record',
          templateId: 'lead-team',
          templateVersion: 1,
          answers: const {'full_name': 'Lee'},
        );
        await templates.setTemplateShared('lead-team', 'lead', _uid);
        await templates.saveTemplate(
          id: 'lead-team',
          name: 'Lead team',
          questions: _extendedQuestions,
        );
        final writer = _FakeSyncWriter();
        final service = _service(writer, templates, records);

        final report = await service.uploadPending(_uid);

        expect(report.failed, 0);
        expect(
          writer.writes.any(
            (write) => write.path.startsWith('users/$_uid/templates/lead-team'),
          ),
          isFalse,
        );

        final templateWrite = writer.writeFor('shared_templates/lead-team');
        expect(templateWrite.data['ownerUid'], _uid);
        expect(templateWrite.data['currentVersion'], 2);
        expect(templateWrite.data['deleted'], isFalse);
        expect(templateWrite.data['updatedAt'], serverTimestamp);

        final versionOne = writer.writeFor(
          'shared_templates/lead-team/versions/1',
        );
        expect(versionOne.data['version'], 1);
        expect(versionOne.data['createdAt'], serverTimestamp);
        final versionTwo = writer.writeFor(
          'shared_templates/lead-team/versions/2',
        );
        expect(versionTwo.data['version'], 2);
        expect((versionTwo.data['questions'] as List), hasLength(2));

        final recordWrite = writer.writeFor(
          'shared_templates/lead-team/records/lead-record',
        );
        expect(recordWrite.data['authorUid'], _uid);
        expect(recordWrite.data['authorName'], 'Active User');
        expect(recordWrite.data['deleted'], isFalse);
        expect(recordWrite.data['updatedAt'], serverTimestamp);
      });
    },
  );

  test(
    'a member never uploads template rows and only uploads own records',
    () async {
      await _withDatabase((database, templates, records) async {
        await templates.createTemplate(
          id: 'member-team',
          name: 'Member team',
          questions: _questions,
        );
        await templates.setTemplateShared('member-team', 'member', _leadUid);
        await records.createRecord(
          id: 'own-record',
          templateId: 'member-team',
          templateVersion: 1,
          answers: const {'full_name': 'Mo'},
        );
        await _insertRecord(
          database,
          id: 'other-record',
          templateId: 'member-team',
          authorUid: _otherUid,
          authorName: 'Other Member',
        );
        final writer = _FakeSyncWriter();
        final service = _service(writer, templates, records);

        final report = await service.uploadPending(_uid);

        expect(report.attempted, 1);
        expect(report.succeeded, 1);
        expect(
          writer.writes.any(
            (write) => write.path == 'shared_templates/member-team',
          ),
          isFalse,
        );
        expect(
          writer.writes.any((write) => write.path.contains('/versions/')),
          isFalse,
        );
        expect(
          writer.writes.any(
            (write) =>
                write.path ==
                'shared_templates/member-team/records/other-record',
          ),
          isFalse,
        );

        final ownWrite = writer.writeFor(
          'shared_templates/member-team/records/own-record',
        );
        expect(ownWrite.data['authorUid'], _uid);
        expect(ownWrite.data['updatedAt'], serverTimestamp);
      });
    },
  );

  test('markAllPending follows the author and lead-shared rules', () async {
    await _withDatabase((database, templates, records) async {
      await templates.createTemplate(
        id: 'personal',
        name: 'Personal',
        questions: _questions,
      );
      await templates.createTemplate(
        id: 'lead-team',
        name: 'Lead team',
        questions: _questions,
      );
      await templates.setTemplateShared('lead-team', 'lead', _uid);
      await templates.createTemplate(
        id: 'member-team',
        name: 'Member team',
        questions: _questions,
      );
      await templates.setTemplateShared('member-team', 'member', _leadUid);

      await _insertRecord(
        database,
        id: 'personal-own',
        templateId: 'personal',
        authorUid: _uid,
        isShared: false,
      );
      await _insertRecord(
        database,
        id: 'personal-other',
        templateId: 'personal',
        authorUid: _otherUid,
        isShared: false,
      );
      await _insertRecord(
        database,
        id: 'lead-own',
        templateId: 'lead-team',
        authorUid: _uid,
      );
      await _insertRecord(
        database,
        id: 'lead-other',
        templateId: 'lead-team',
        authorUid: _otherUid,
        authorName: 'Other Member',
      );
      await _insertRecord(
        database,
        id: 'member-own',
        templateId: 'member-team',
        authorUid: _uid,
      );
      await _insertRecord(
        database,
        id: 'member-other',
        templateId: 'member-team',
        authorUid: _otherUid,
        authorName: 'Other Member',
      );

      await _setAllSynced(database);
      final writer = _FakeSyncWriter();
      final service = _service(writer, templates, records);

      await service.queueAllLocalData();

      expect(await _templateStatus(database, 'personal'), 'pending');
      expect(await _templateStatus(database, 'lead-team'), 'pending');
      expect(await _templateStatus(database, 'member-team'), 'synced');

      expect(await _recordStatus(database, 'personal-own'), 'pending');
      expect(await _recordStatus(database, 'personal-other'), 'synced');
      expect(await _recordStatus(database, 'lead-own'), 'pending');
      expect(await _recordStatus(database, 'lead-other'), 'pending');
      expect(await _recordStatus(database, 'member-own'), 'pending');
      expect(await _recordStatus(database, 'member-other'), 'synced');

      final templateIds = (await templates.getSyncItems())
          .map((item) => item.id)
          .toSet();
      expect(templateIds, containsAll(['personal', 'lead-team']));
      expect(templateIds, isNot(contains('member-team')));

      final recordIds = (await records.getSyncItems())
          .map((item) => item.record.id)
          .toSet();
      expect(
        recordIds,
        containsAll(['personal-own', 'lead-own', 'lead-other', 'member-own']),
      );
      expect(recordIds, isNot(contains('personal-other')));
      expect(recordIds, isNot(contains('member-other')));
    });
  });

  test(
    'shared deletes are tombstones and personal deletes stay hard',
    () async {
      await _withDatabase((database, templates, records) async {
        await templates.createTemplate(
          id: 'lead-team',
          name: 'Lead team',
          questions: _questions,
        );
        await records.createRecord(
          id: 'lead-record',
          templateId: 'lead-team',
          templateVersion: 1,
          answers: const {'full_name': 'Lee'},
        );
        await templates.setTemplateShared('lead-team', 'lead', _uid);
        await templates.deleteTemplate('lead-team');

        await templates.createTemplate(
          id: 'personal',
          name: 'Personal',
          questions: _questions,
        );
        await records.createRecord(
          id: 'personal-record',
          templateId: 'personal',
          templateVersion: 1,
          answers: const {'full_name': 'Amina'},
        );
        await templates.deleteTemplate('personal');

        final writer = _FakeSyncWriter();
        writer.queries['users/$_uid/records|templateId|personal'] = [
          'personal-record',
        ];
        writer.listings['users/$_uid/templates/personal/versions'] = ['1'];
        final service = _service(writer, templates, records);

        await service.uploadPending(_uid);

        final sharedTemplate = writer.writeFor('shared_templates/lead-team');
        expect(sharedTemplate.isUpdate, isTrue);
        expect(sharedTemplate.data, {
          'deleted': true,
          'updatedAt': serverTimestamp,
        });
        final sharedRecord = writer.writeFor(
          'shared_templates/lead-team/records/lead-record',
        );
        expect(sharedRecord.isUpdate, isTrue);
        expect(sharedRecord.data, {
          'deleted': true,
          'updatedAt': serverTimestamp,
        });

        expect(
          writer.deletes,
          containsAll([
            'users/$_uid/records/personal-record',
            'users/$_uid/templates/personal/versions/1',
            'users/$_uid/templates/personal',
          ]),
        );
        expect(
          writer.deletes.any((path) => path.startsWith('shared_templates/')),
          isFalse,
        );
      });
    },
  );

  test('a queued live member record is not rewritten by the lead', () async {
    await _withDatabase((database, templates, records) async {
      await templates.createTemplate(
        id: 'lead-team',
        name: 'Lead team',
        questions: _questions,
      );
      await templates.setTemplateShared('lead-team', 'lead', _uid);
      await _insertRecord(
        database,
        id: 'other-live',
        templateId: 'lead-team',
        authorUid: _otherUid,
        authorName: 'Other Member',
      );
      await _insertRecord(
        database,
        id: 'other-deleted',
        templateId: 'lead-team',
        authorUid: _otherUid,
        authorName: 'Other Member',
        deleted: true,
      );
      final writer = _FakeSyncWriter();
      final service = _service(writer, templates, records);

      await service.uploadPending(_uid);

      expect(
        writer.writes.any(
          (write) =>
              write.path == 'shared_templates/lead-team/records/other-live',
        ),
        isFalse,
      );
      expect(await _recordStatus(database, 'other-live'), 'synced');

      final tombstone = writer.writeFor(
        'shared_templates/lead-team/records/other-deleted',
      );
      expect(tombstone.isUpdate, isTrue);
      expect(tombstone.data['deleted'], isTrue);
      expect(tombstone.data['updatedAt'], serverTimestamp);
    });
  });

  test(
    'a permission-denied write is marked failed with a clear message',
    () async {
      await _withDatabase((database, templates, records) async {
        await templates.createTemplate(
          id: 'lead-team',
          name: 'Lead team',
          questions: _questions,
        );
        await records.createRecord(
          id: 'lead-record',
          templateId: 'lead-team',
          templateVersion: 1,
          answers: const {'full_name': 'Lee'},
        );
        await templates.setTemplateShared('lead-team', 'lead', _uid);
        final writer = _FakeSyncWriter()..denyPath = 'records/lead-record';
        final service = _service(writer, templates, records);

        final report = await service.uploadPending(_uid);

        expect(report.failed, 1);
        expect(report.failureMessage, contains('Permission denied'));
        expect(report.failureMessage, contains('removed'));
        expect(await _recordStatus(database, 'lead-record'), 'failed');
        expect(await _templateStatus(database, 'lead-team'), 'synced');
      });
    },
  );
}

SyncService _service(
  SyncWriter writer,
  TemplateRepository templates,
  RecordRepository records,
) {
  return SyncService(
    writer: writer,
    templateRepository: templates,
    recordRepository: records,
  );
}

Future<void> _insertRecord(
  AppDatabase database, {
  required String id,
  required String templateId,
  required String authorUid,
  String? authorName,
  bool isShared = true,
  bool deleted = false,
}) async {
  final db = await database.database;
  const timestamp = '2026-11-21T08:00:00.000Z';
  await db.insert('records', {
    'id': id,
    'template_id': templateId,
    'owner_uid': _uid,
    'template_version': 1,
    'answers_json': jsonEncode({'full_name': 'Name $id'}),
    'created_at': timestamp,
    'updated_at': timestamp,
    'sync_status': SyncStatus.pending.name,
    'deleted': deleted ? 1 : 0,
    'author_uid': authorUid,
    'author_name': authorName,
    'is_shared': isShared ? 1 : 0,
  });
}

Future<void> _setAllSynced(AppDatabase database) async {
  final db = await database.database;
  await db.update('templates', {'sync_status': SyncStatus.synced.name});
  await db.update('records', {'sync_status': SyncStatus.synced.name});
}

Future<String?> _templateStatus(AppDatabase database, String id) async {
  final db = await database.database;
  final rows = await db.query(
    'templates',
    columns: const ['sync_status'],
    where: 'id = ?',
    whereArgs: [id],
    limit: 1,
  );
  return rows.isEmpty ? null : rows.first['sync_status'] as String?;
}

Future<String?> _recordStatus(AppDatabase database, String id) async {
  final db = await database.database;
  final rows = await db.query(
    'records',
    columns: const ['sync_status'],
    where: 'id = ?',
    whereArgs: [id],
    limit: 1,
  );
  return rows.isEmpty ? null : rows.first['sync_status'] as String?;
}

Future<void> _withDatabase(
  Future<void> Function(
    AppDatabase database,
    TemplateRepository templates,
    RecordRepository records,
  )
  body,
) async {
  final directory = await Directory.systemTemp.createTemp(
    'syncleaf_sync_service_',
  );
  final database = AppDatabase(
    factory: databaseFactoryFfi,
    path: p.join(directory.path, 'sync.db'),
  );
  await database.activateUser(_uid, displayName: 'Active User');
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

class _Write {
  const _Write(
    this.path,
    this.data, {
    required this.merge,
    this.isUpdate = false,
  });

  final String path;
  final Map<String, Object?> data;
  final bool merge;
  final bool isUpdate;
}

class _FakeSyncWriter implements SyncWriter {
  final List<_Write> writes = [];
  final List<String> deletes = [];
  final Map<String, List<String>> listings = {};
  final Map<String, List<String>> queries = {};
  String? denyPath;

  _Write writeFor(String path) =>
      writes.lastWhere((write) => write.path == path);

  void _maybeDeny(String path) {
    if (denyPath != null && path.contains(denyPath!)) {
      throw const SyncPermissionDeniedException();
    }
  }

  @override
  Future<void> setDocument(
    String path,
    Map<String, Object?> data, {
    bool merge = false,
  }) async {
    _maybeDeny(path);
    writes.add(_Write(path, Map.of(data), merge: merge));
  }

  @override
  Future<void> updateDocument(String path, Map<String, Object?> data) async {
    _maybeDeny(path);
    writes.add(_Write(path, Map.of(data), merge: false, isUpdate: true));
  }

  @override
  Future<void> deleteDocument(String path) async {
    _maybeDeny(path);
    deletes.add(path);
  }

  @override
  Future<List<String>> listDocumentIds(String collectionPath) async {
    _maybeDeny(collectionPath);
    return listings[collectionPath] ?? const [];
  }

  @override
  Future<List<String>> queryDocumentIds(
    String collectionPath,
    String field,
    Object? value,
  ) async {
    _maybeDeny(collectionPath);
    return queries['$collectionPath|$field|$value'] ?? const [];
  }
}
