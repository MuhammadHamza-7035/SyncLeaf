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

const _uid = 'member-user';
const _leadUid = 'lead-user';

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

  test('team templates and every member record appear locally', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeSharedReader([
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(
            id: 'team-a',
            ownerUid: _leadUid,
            currentVersion: 2,
            versions: [1, 2],
          ),
          records: [
            _record(
              id: 'lead-record',
              authorUid: _leadUid,
              authorName: 'Lee Lead',
              answers: const {'full_name': 'Lee'},
            ),
            _record(
              id: 'member-record',
              authorUid: 'other-member',
              authorName: 'Mo Member',
              answers: const {'full_name': 'Mo'},
            ),
          ],
        ),
      ]);
      final service = _service(reader, templates, records);

      final report = await service.pullShared(_uid);

      expect(report.templates, 1);
      expect(report.records, 2);
      expect(report.removedTemplates, 0);

      final template = await templates.getTemplate('team-a');
      expect(template, isNotNull);
      expect(template!.name, 'Shared Survey');
      expect(template.version, 2);
      expect(template.isShared, isTrue);
      expect(template.shareRole, 'member');
      expect(template.sharedOwnerUid, _leadUid);
      expect(await templates.getVersions('team-a'), [1, 2]);

      final loaded = await records.getRecords('team-a');
      expect(loaded.map((record) => record.id).toSet(), {
        'lead-record',
        'member-record',
      });
      final memberRecord = loaded.firstWhere(
        (record) => record.id == 'member-record',
      );
      expect(memberRecord.authorUid, 'other-member');
      expect(memberRecord.authorName, 'Mo Member');
      expect(memberRecord.isShared, isTrue);
      expect(memberRecord.syncStatus, SyncStatus.synced);

      final db = await database.database;
      final templateRow = (await db.query(
        'templates',
        where: 'id = ?',
        whereArgs: ['team-a'],
      )).single;
      expect(templateRow['owner_uid'], _uid);
      expect(templateRow['is_shared'], 1);
      expect(templateRow['share_role'], 'member');
      expect(templateRow['sync_status'], 'synced');
      expect(templateRow['updated_at'], '2026-11-22T10:15:30.000Z');

      final recordRow = (await db.query(
        'records',
        where: 'id = ?',
        whereArgs: ['member-record'],
      )).single;
      expect(recordRow['owner_uid'], _uid);
      expect(recordRow['is_shared'], 1);
      expect(recordRow['sync_status'], 'synced');
      expect(recordRow['author_uid'], 'other-member');
      expect(recordRow['created_at'], '2026-11-21T08:00:00.000Z');
      expect(recordRow['updated_at'], '2026-11-21T09:30:00.000Z');

      // A member never reads the member list, so no local member rows appear.
      expect(await _teamMemberRows(db, 'team-a'), isEmpty);
    });
  });

  test(
    'older local versions are kept while newer cloud versions arrive',
    () async {
      await _withDatabase((database, templates, records) async {
        final reader = _FakeSharedReader([
          SharedTeamPull(
            templateId: 'team-a',
            template: _template(
              id: 'team-a',
              ownerUid: _leadUid,
              currentVersion: 2,
              versions: [1, 2],
            ),
          ),
        ]);
        final service = _service(reader, templates, records);
        await service.pullShared(_uid);
        expect(await templates.getVersions('team-a'), [1, 2]);

        reader.teams = [
          SharedTeamPull(
            templateId: 'team-a',
            template: _template(
              id: 'team-a',
              ownerUid: _leadUid,
              currentVersion: 3,
              versions: [1, 3],
            ),
          ),
        ];
        await service.pullShared(_uid);

        expect(await templates.getVersions('team-a'), [1, 2, 3]);
        final template = await templates.getTemplate('team-a');
        expect(template!.version, 3);
      });
    },
  );

  test('cloud tombstones apply to synced team records only', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeSharedReader([
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid),
          records: [
            _record(id: 'record-1', answers: const {'full_name': 'Amina'}),
          ],
        ),
      ]);
      final service = _service(reader, templates, records);
      await service.pullShared(_uid);
      expect(await records.getRecord('team-a', 'record-1'), isNotNull);

      reader.teams = [
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid),
          records: [
            _record(
              id: 'record-1',
              answers: const {'full_name': 'Amina'},
              deleted: true,
              updatedAt: '2026-11-23T07:00:00.000Z',
            ),
          ],
        ),
      ];
      await service.pullShared(_uid);

      expect(await records.getRecord('team-a', 'record-1'), isNull);
      final db = await database.database;
      final row = (await db.query(
        'records',
        where: 'id = ?',
        whereArgs: ['record-1'],
      )).single;
      expect(row['deleted'], 1);
      expect(row['sync_status'], 'synced');
      expect(row['updated_at'], '2026-11-23T07:00:00.000Z');
    });
  });

  test('a cloud-deleted team template is removed locally', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeSharedReader([
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid),
        ),
      ]);
      final service = _service(reader, templates, records);
      await service.pullShared(_uid);
      expect(await templates.getTemplate('team-a'), isNotNull);

      reader.teams = [
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid, deleted: true),
        ),
      ];
      final report = await service.pullShared(_uid);

      expect(report.removedTemplates, 1);
      expect(await templates.getTemplate('team-a'), isNull);
      expect(reader.deletedIndexEntries, ['team-a']);
    });
  });

  test('a network failure fails the whole pull', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeSharedReader([
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid),
        ),
      ])..failure = StateError('offline');
      final service = _service(reader, templates, records);

      await expectLater(service.pullShared(_uid), throwsA(isA<StateError>()));
      expect(await templates.getTemplate('team-a'), isNull);
    });
  });

  test('pending team rows are never overwritten or tombstoned', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeSharedReader([
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid),
        ),
      ]);
      final service = _service(reader, templates, records);
      await service.pullShared(_uid);

      await records.createRecord(
        id: 'pending-record',
        templateId: 'team-a',
        templateVersion: 1,
        answers: const {'full_name': 'Local edit'},
      );

      reader.teams = [
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid),
          records: [
            _record(
              id: 'pending-record',
              answers: const {'full_name': 'Cloud copy'},
            ),
          ],
        ),
      ];
      await service.pullShared(_uid);

      var record = await records.getRecord('team-a', 'pending-record');
      expect(record, isNotNull);
      expect(record!.answers['full_name'], 'Local edit');
      expect(record.syncStatus, SyncStatus.pending);

      reader.teams = [
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid),
          records: [
            _record(
              id: 'pending-record',
              answers: const {'full_name': 'Cloud copy'},
              deleted: true,
            ),
          ],
        ),
      ];
      await service.pullShared(_uid);

      record = await records.getRecord('team-a', 'pending-record');
      expect(record, isNotNull);
      expect(record!.answers['full_name'], 'Local edit');
      expect(record.syncStatus, SyncStatus.pending);
      final db = await database.database;
      final row = (await db.query(
        'records',
        where: 'id = ?',
        whereArgs: ['pending-record'],
      )).single;
      expect(row['deleted'], 0);
    });
  });

  test('a removed team is deleted locally and the pull continues', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeSharedReader([
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _leadUid),
          records: [
            _record(id: 'record-1', answers: const {'full_name': 'Amina'}),
          ],
        ),
        SharedTeamPull(
          templateId: 'team-b',
          template: _template(id: 'team-b', ownerUid: _leadUid),
        ),
      ]);
      final service = _service(reader, templates, records);
      await service.pullShared(_uid);
      expect(await templates.getTemplate('team-a'), isNotNull);
      expect(await records.getRecord('team-a', 'record-1'), isNotNull);

      reader.teams = [
        const SharedTeamPull.removed(templateId: 'team-a'),
        SharedTeamPull(
          templateId: 'team-b',
          template: _template(id: 'team-b', ownerUid: _leadUid),
        ),
      ];
      final report = await service.pullShared(_uid);

      expect(report.removedTemplates, 1);
      expect(await templates.getTemplate('team-a'), isNull);
      expect(await records.getRecord('team-a', 'record-1'), isNull);
      expect(await templates.getTemplate('team-b'), isNotNull);
      expect(reader.deletedIndexEntries, ['team-a']);

      final db = await database.database;
      final rows = await db.query(
        'records',
        where: 'template_id = ?',
        whereArgs: ['team-a'],
      );
      expect(rows, isEmpty);
    });
  });

  test('the lead local member list drops removed members', () async {
    await _withDatabase((database, templates, records) async {
      final reader = _FakeSharedReader([
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _uid),
          members: const [
            SharedCloudMember(
              memberUid: _uid,
              role: 'lead',
              displayName: 'Lee Lead',
              joinedAt: '2026-11-20T10:00:00.000Z',
            ),
            SharedCloudMember(
              memberUid: 'gone-member',
              role: 'member',
              displayName: 'Gone Member',
              joinedAt: '2026-11-20T11:00:00.000Z',
            ),
          ],
        ),
      ]);
      final service = _service(reader, templates, records);
      await service.pullShared(_uid);

      final db = await database.database;
      expect(await _teamMemberRows(db, 'team-a'), hasLength(2));

      reader.teams = [
        SharedTeamPull(
          templateId: 'team-a',
          template: _template(id: 'team-a', ownerUid: _uid),
          members: const [
            SharedCloudMember(
              memberUid: _uid,
              role: 'lead',
              displayName: 'Lee Lead',
              joinedAt: '2026-11-20T10:00:00.000Z',
            ),
          ],
        ),
      ];
      await service.pullShared(_uid);

      final rows = await _teamMemberRows(db, 'team-a');
      expect(rows.map((row) => row['member_uid']), [_uid]);
    });
  });
}

CloudRestoreService _service(
  SharedCloudReader reader,
  TemplateRepository templates,
  RecordRepository records,
) {
  return CloudRestoreService(
    sharedReader: reader,
    templateRepository: templates,
    recordRepository: records,
  );
}

SharedCloudTemplate _template({
  required String id,
  required String ownerUid,
  int currentVersion = 1,
  List<int> versions = const [1],
  bool deleted = false,
}) {
  return SharedCloudTemplate(
    id: id,
    ownerUid: ownerUid,
    name: 'Shared Survey',
    currentVersion: currentVersion,
    updatedAt: '2026-11-22T10:15:30.000Z',
    deleted: deleted,
    versions: [
      for (final version in versions)
        CloudTemplateVersion(
          templateId: id,
          version: version,
          questions: _questions,
        ),
    ],
  );
}

SharedCloudRecord _record({
  required String id,
  Map<String, Object?> answers = const {'full_name': 'Amina'},
  String? authorUid = _leadUid,
  String? authorName = 'Lee Lead',
  bool deleted = false,
  String updatedAt = '2026-11-21T09:30:00.000Z',
}) {
  return SharedCloudRecord(
    id: id,
    templateId: 'team-a',
    templateVersion: 1,
    answers: answers,
    authorUid: authorUid,
    authorName: authorName,
    createdAt: '2026-11-21T08:00:00.000Z',
    updatedAt: updatedAt,
    deleted: deleted,
  );
}

Future<List<Map<String, Object?>>> _teamMemberRows(
  Database db,
  String templateId,
) async {
  return db.query(
    'team_members',
    where: 'template_id = ?',
    whereArgs: [templateId],
  );
}

Future<void> _withDatabase(
  Future<void> Function(
    AppDatabase database,
    TemplateRepository templates,
    RecordRepository records,
  )
  body,
) async {
  final directory = await Directory.systemTemp.createTemp('syncleaf_pull_');
  final database = AppDatabase(
    factory: databaseFactoryFfi,
    path: p.join(directory.path, 'pull.db'),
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

class _FakeSharedReader implements SharedCloudReader, SharedIndexCleaner {
  _FakeSharedReader(this.teams);

  List<SharedTeamPull> teams;
  final List<String> deletedIndexEntries = [];
  Object? failure;

  @override
  Future<List<SharedTeamPull>> readSharedTeams(String uid) async {
    final error = failure;
    if (error != null) throw error;
    return teams;
  }

  @override
  Future<void> deleteSharedIndex(String uid, String templateId) async {
    deletedIndexEntries.add(templateId);
  }
}
