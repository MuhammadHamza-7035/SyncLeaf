import 'dart:convert';

import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../models/form_question.dart';
import '../../models/form_record.dart';
import '../../models/form_template.dart';
import '../../services/restore_service.dart';
import '../local/app_database.dart';
import 'permission_exception.dart';

export 'permission_exception.dart';

class TemplateNameException implements Exception {
  const TemplateNameException(this.message);

  final String message;

  @override
  String toString() => message;
}

class TemplateSyncItem {
  const TemplateSyncItem({
    required this.id,
    required this.name,
    required this.currentVersion,
    required this.updatedAt,
    required this.deleted,
    required this.status,
    this.isShared = false,
    this.shareRole,
    this.sharedOwnerUid,
  });

  final String id;
  final String name;
  final int currentVersion;
  final String updatedAt;
  final bool deleted;
  final SyncStatus status;
  final bool isShared;
  final String? shareRole;
  final String? sharedOwnerUid;
}

class CloudTemplateRestoreResult {
  const CloudTemplateRestoreResult({
    required this.restored,
    required this.skipped,
    this.restoredIds = const {},
  });

  final int restored;
  final int skipped;
  final Set<String> restoredIds;
}

class SharedTemplatePullResult {
  const SharedTemplatePullResult({
    required this.restored,
    required this.skipped,
    required this.removed,
    required this.cloudDeleted,
  });

  final bool restored;
  final bool skipped;

  /// The local copy was deleted (or did not exist) and can be forgotten.
  final bool removed;

  /// The cloud document is a tombstone.
  final bool cloudDeleted;
}

class TemplateRepository {
  TemplateRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  /// Upserts cloud templates as synced, one transaction per template.
  ///
  /// Local-only rows and pending or failed rows always win, and nothing local
  /// is ever deleted. Any template whose local row is pending or failed is
  /// skipped and counted. Template names bypass [_validateName] because cloud
  /// data is already the user's own.
  Future<CloudTemplateRestoreResult> restoreFromCloud(
    String uid,
    List<CloudTemplate> templates,
  ) async {
    final db = await _database.database;
    var restored = 0;
    var skipped = 0;
    final restoredIds = <String>{};

    for (final template in templates) {
      // Limitation: cloud tombstones are not applied. Deleted documents are
      // simply not restored, so local rows are never removed.
      if (template.deleted || template.versions.isEmpty) {
        skipped++;
        continue;
      }

      var didRestore = false;
      await db.transaction((txn) async {
        final existing = await txn.query(
          'templates',
          columns: const ['owner_uid', 'sync_status'],
          where: 'id = ?',
          whereArgs: [template.id],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          final row = existing.first;
          if (row['owner_uid'] != uid) return;
          final status = row['sync_status'];
          if (status == SyncStatus.pending.name ||
              status == SyncStatus.failed.name) {
            return;
          }
        }

        final version = template.effectiveVersion;
        if (existing.isEmpty) {
          await txn.insert('templates', {
            'id': template.id,
            'owner_uid': uid,
            'name': template.name,
            'current_version': version,
            'updated_at': normaliseCloudTimestamp(template.updatedAt),
            'sync_status': SyncStatus.synced.name,
            'deleted': 0,
          });
        } else {
          await txn.update(
            'templates',
            {
              'owner_uid': uid,
              'name': template.name,
              'current_version': version,
              'updated_at': normaliseCloudTimestamp(template.updatedAt),
              'sync_status': SyncStatus.synced.name,
              'deleted': 0,
            },
            where: 'id = ? AND owner_uid = ?',
            whereArgs: [template.id, uid],
          );
        }

        await txn.delete(
          'template_versions',
          where: 'template_id = ? AND owner_uid = ?',
          whereArgs: [template.id, uid],
        );
        for (final version in template.versions) {
          await txn.insert('template_versions', {
            'template_id': template.id,
            'owner_uid': uid,
            'version': version.version,
            'questions_json': jsonEncode(
              version.questions.map(_questionToMap).toList(),
            ),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        didRestore = true;
      });

      if (didRestore) {
        restored++;
        restoredIds.add(template.id);
      } else {
        skipped++;
      }
    }

    return CloudTemplateRestoreResult(
      restored: restored,
      skipped: skipped,
      restoredIds: restoredIds,
    );
  }

  /// Upserts one shared template as synced and keeps every older local
  /// version. Pending or failed local templates are never overwritten.
  ///
  /// A cloud tombstone removes the local copy (only when the local row is not
  /// pending or failed). For the lead, the local member list is matched to the
  /// cloud list so removed members disappear.
  Future<SharedTemplatePullResult> pullSharedTemplate(
    String uid,
    SharedCloudTemplate template, {
    required String role,
    List<SharedCloudMember> members = const [],
  }) async {
    final db = await _database.database;
    var restored = false;
    var skipped = false;
    var removed = false;

    await db.transaction((txn) async {
      final existing = await txn.query(
        'templates',
        columns: const ['owner_uid', 'sync_status'],
        where: 'id = ?',
        whereArgs: [template.id],
        limit: 1,
      );

      if (existing.isNotEmpty) {
        final row = existing.first;
        if (row['owner_uid'] != uid) {
          skipped = true;
          return;
        }
        final status = row['sync_status'];
        if (status == SyncStatus.pending.name ||
            status == SyncStatus.failed.name) {
          skipped = true;
          return;
        }
      }

      if (template.deleted) {
        await _deleteLocalTemplateRows(txn, uid, template.id);
        removed = true;
        return;
      }

      final version = template.effectiveVersion;
      final updatedAt = normaliseCloudTimestamp(template.updatedAt);
      final values = <String, Object?>{
        'name': template.name,
        'current_version': version,
        'updated_at': updatedAt,
        'sync_status': SyncStatus.synced.name,
        'deleted': 0,
        'is_shared': 1,
        'share_role': role,
        'shared_owner_uid': template.ownerUid,
      };

      if (existing.isEmpty) {
        await txn.insert('templates', {
          'id': template.id,
          'owner_uid': uid,
          ...values,
        });
      } else {
        await txn.update(
          'templates',
          values,
          where: 'id = ? AND owner_uid = ?',
          whereArgs: [template.id, uid],
        );
      }

      // Upsert cloud versions only; local versions the cloud did not return
      // stay on the device.
      for (final cloudVersion in template.versions) {
        await txn.insert('template_versions', {
          'template_id': template.id,
          'owner_uid': uid,
          'version': cloudVersion.version,
          'questions_json': jsonEncode(
            cloudVersion.questions.map(_questionToMap).toList(),
          ),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      if (role == 'lead') {
        await _syncSharedMembers(txn, uid, template.id, members);
      }
      restored = true;
    });

    return SharedTemplatePullResult(
      restored: restored,
      skipped: skipped,
      removed: removed,
      cloudDeleted: template.deleted,
    );
  }

  /// Deletes a shared template's local rows. Returns false when the row is
  /// pending or failed, so an unsynced local change is never lost. A member
  /// leaving can pass [force] because the cloud membership is already gone.
  Future<bool> removeSharedTemplate(
    String uid,
    String templateId, {
    bool force = false,
  }) async {
    final db = await _database.database;
    var removed = false;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'templates',
        columns: const ['sync_status'],
        where: 'id = ? AND owner_uid = ?',
        whereArgs: [templateId, uid],
        limit: 1,
      );
      if (!force && rows.isNotEmpty) {
        final status = rows.first['sync_status'];
        if (status == SyncStatus.pending.name ||
            status == SyncStatus.failed.name) {
          return;
        }
      }
      await _deleteLocalTemplateRows(txn, uid, templateId);
      removed = true;
    });
    return removed;
  }

  Future<void> _syncSharedMembers(
    DatabaseExecutor txn,
    String uid,
    String templateId,
    List<SharedCloudMember> members,
  ) async {
    final keep = {for (final member in members) member.memberUid};
    final existing = await txn.query(
      'team_members',
      columns: const ['member_uid'],
      where: 'owner_uid = ? AND template_id = ?',
      whereArgs: [uid, templateId],
    );
    for (final row in existing) {
      final memberUid = row['member_uid'] as String;
      if (keep.contains(memberUid)) continue;
      await txn.delete(
        'team_members',
        where: 'owner_uid = ? AND template_id = ? AND member_uid = ?',
        whereArgs: [uid, templateId, memberUid],
      );
    }

    final now = DateTime.now().toUtc().toIso8601String();
    for (final member in members) {
      await txn.insert('team_members', {
        'owner_uid': uid,
        'template_id': templateId,
        'member_uid': member.memberUid,
        'display_name': member.displayName,
        'role': member.role,
        'updated_at': member.joinedAt ?? now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> _deleteLocalTemplateRows(
    DatabaseExecutor txn,
    String uid,
    String templateId,
  ) async {
    await txn.delete(
      'record_drafts',
      where: 'template_id = ? AND owner_uid = ?',
      whereArgs: [templateId, uid],
    );
    await txn.delete(
      'records',
      where: 'template_id = ? AND owner_uid = ?',
      whereArgs: [templateId, uid],
    );
    await txn.delete(
      'template_versions',
      where: 'template_id = ? AND owner_uid = ?',
      whereArgs: [templateId, uid],
    );
    await txn.delete(
      'team_members',
      where: 'owner_uid = ? AND template_id = ?',
      whereArgs: [uid, templateId],
    );
    await txn.delete(
      'team_invites',
      where: 'owner_uid = ? AND template_id = ?',
      whereArgs: [uid, templateId],
    );
    await txn.delete(
      'templates',
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [templateId, uid],
    );
  }

  Future<List<FormTemplate>> getTemplates() async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const [];
    final db = await _database.database;
    final rows = await db.query(
      'templates',
      where: 'owner_uid = ? AND deleted = 0',
      whereArgs: [ownerUid],
      orderBy: 'updated_at DESC',
    );

    final templates = <FormTemplate>[];
    for (final row in rows) {
      final id = row['id'] as String;
      final version = row['current_version'] as int;
      final questions = await getQuestions(id, version);
      final recordCountRow = await db.rawQuery(
        'SELECT COUNT(*) AS count FROM records '
        'WHERE template_id = ? AND owner_uid = ? AND deleted = 0',
        [id, ownerUid],
      );
      templates.add(
        FormTemplate(
          id: id,
          name: row['name'] as String,
          version: version,
          questions: questions,
          questionCount: questions.length,
          recordCount: (recordCountRow.first['count'] as num?)?.toInt() ?? 0,
          isShared: row['is_shared'] == 1,
          shareRole: row['share_role'] as String?,
          sharedOwnerUid: row['shared_owner_uid'] as String?,
        ),
      );
    }
    return templates;
  }

  Future<FormTemplate?> getTemplate(String id) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return null;
    final db = await _database.database;
    final rows = await db.query(
      'templates',
      where: 'id = ? AND owner_uid = ? AND deleted = 0',
      whereArgs: [id, ownerUid],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final version = row['current_version'] as int;
    final questions = await getQuestions(id, version);
    final recordCountRow = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM records '
      'WHERE template_id = ? AND owner_uid = ? AND deleted = 0',
      [id, ownerUid],
    );
    return FormTemplate(
      id: id,
      name: row['name'] as String,
      version: version,
      questions: questions,
      questionCount: questions.length,
      recordCount: (recordCountRow.first['count'] as num?)?.toInt() ?? 0,
      isShared: row['is_shared'] == 1,
      shareRole: row['share_role'] as String?,
      sharedOwnerUid: row['shared_owner_uid'] as String?,
    );
  }

  Future<List<TemplateSyncItem>> getSyncItems({bool includeAll = false}) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const [];
    final db = await _database.database;
    // Personal templates and the lead's shared templates are uploadable. A
    // member's shared template is a read-only copy and never uploaded.
    final conditions = <String>[
      'owner_uid = ?',
      '(is_shared = 0 OR share_role = ?)',
    ];
    final args = <Object?>[ownerUid, 'lead'];
    if (!includeAll) {
      conditions.add('sync_status IN (?, ?)');
      args.addAll([SyncStatus.pending.name, SyncStatus.failed.name]);
    }
    final rows = await db.query(
      'templates',
      where: conditions.join(' AND '),
      whereArgs: args,
      orderBy: 'updated_at ASC',
    );
    return rows
        .map(
          (row) => TemplateSyncItem(
            id: row['id'] as String,
            name: row['name'] as String,
            currentVersion: row['current_version'] as int,
            updatedAt: row['updated_at'] as String,
            deleted: row['deleted'] == 1,
            status: SyncStatus.values.firstWhere(
              (status) => status.name == row['sync_status'],
              orElse: () => SyncStatus.pending,
            ),
            isShared: row['is_shared'] == 1,
            shareRole: row['share_role'] as String?,
            sharedOwnerUid: row['shared_owner_uid'] as String?,
          ),
        )
        .toList();
  }

  Future<List<FormQuestion>> getAllQuestions(String templateId) async {
    final versions = await getVersions(templateId);
    final questions = <FormQuestion>[];
    for (final version in versions) {
      questions.addAll(await getQuestions(templateId, version));
    }
    return questions;
  }

  Future<bool> setSyncStatus(
    String id,
    SyncStatus status, {
    required String expectedUpdatedAt,
  }) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final changed = await db.update(
      'templates',
      {'sync_status': status.name},
      where: 'id = ? AND owner_uid = ? AND updated_at = ?',
      whereArgs: [id, ownerUid, expectedUpdatedAt],
    );
    return changed > 0;
  }

  Future<void> markAllPending({Set<String> excludeIds = const {}}) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final conditions = <String>[
      'owner_uid = ?',
      '(is_shared = 0 OR share_role = ?)',
    ];
    final args = <Object?>[ownerUid, 'lead'];
    if (excludeIds.isNotEmpty) {
      final excluded = excludeIds.toList(growable: false);
      final placeholders = List.filled(excluded.length, '?').join(', ');
      conditions.add('id NOT IN ($placeholders)');
      args.addAll(excluded);
    }
    await db.update(
      'templates',
      {'sync_status': SyncStatus.pending.name},
      where: conditions.join(' AND '),
      whereArgs: args,
    );
  }

  Future<Map<SyncStatus, int>> syncCounts() async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const {};
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT sync_status, COUNT(*) AS count FROM templates '
      'WHERE owner_uid = ? GROUP BY sync_status',
      [ownerUid],
    );
    return {
      for (final row in rows)
        SyncStatus.values.firstWhere(
          (status) => status.name == row['sync_status'],
          orElse: () => SyncStatus.pending,
        ): (row['count'] as num)
            .toInt(),
    };
  }

  Future<int> pendingCount() async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return 0;
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM templates '
      'WHERE owner_uid = ? AND sync_status = ?',
      [ownerUid, 'pending'],
    );
    return (rows.first['count'] as num?)?.toInt() ?? 0;
  }

  Future<List<int>> getVersions(String id) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const [];
    final db = await _database.database;
    final rows = await db.query(
      'template_versions',
      columns: const ['version'],
      where: 'template_id = ? AND owner_uid = ?',
      whereArgs: [id, ownerUid],
      orderBy: 'version ASC',
    );
    return rows.map((row) => row['version'] as int).toList();
  }

  Future<List<FormQuestion>> getQuestions(String id, int version) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const [];
    final db = await _database.database;
    final rows = await db.query(
      'template_versions',
      where: 'template_id = ? AND owner_uid = ? AND version = ?',
      whereArgs: [id, ownerUid, version],
      limit: 1,
    );
    if (rows.isEmpty) return const [];

    final decoded = jsonDecode(rows.first['questions_json'] as String);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((item) => _questionFromMap(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<FormTemplate> createTemplate({
    required String id,
    required String name,
    required List<FormQuestion> questions,
  }) async {
    final templateName = await _validateName(name);
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert('templates', {
        'id': id,
        'owner_uid': ownerUid,
        'name': templateName,
        'current_version': 1,
        'updated_at': now,
        'sync_status': 'pending',
        'deleted': 0,
      });
      await txn.insert('template_versions', {
        'template_id': id,
        'owner_uid': ownerUid,
        'version': 1,
        'questions_json': jsonEncode(questions.map(_questionToMap).toList()),
      });
    });

    return (await getTemplate(id))!;
  }

  Future<void> setTemplateShared(
    String templateId,
    String role,
    String ownerUid,
  ) async {
    final activeUid = _requireOwner();
    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.update(
        'templates',
        {'is_shared': 1, 'share_role': role, 'shared_owner_uid': ownerUid},
        where: 'id = ? AND owner_uid = ?',
        whereArgs: [templateId, activeUid],
      );
      await txn.update(
        'records',
        {'is_shared': 1},
        where: 'template_id = ? AND owner_uid = ?',
        whereArgs: [templateId, activeUid],
      );
      await txn.update(
        'records',
        {'author_uid': activeUid},
        where: 'template_id = ? AND owner_uid = ? AND author_uid IS NULL',
        whereArgs: [templateId, activeUid],
      );
    });
  }

  Future<FormTemplate> importTemplate({
    required String id,
    required String name,
    required List<FormQuestion> questions,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const TemplateNameException('Enter a template name.');
    }
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final templateName = await _uniqueImportName(trimmed);
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert('templates', {
        'id': id,
        'owner_uid': ownerUid,
        'name': templateName,
        'current_version': 1,
        'updated_at': now,
        'sync_status': 'pending',
        'deleted': 0,
      });
      await txn.insert('template_versions', {
        'template_id': id,
        'owner_uid': ownerUid,
        'version': 1,
        'questions_json': jsonEncode(questions.map(_questionToMap).toList()),
      });
    });

    return (await getTemplate(id))!;
  }

  Future<String> _uniqueImportName(String base) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final rows = await db.query(
      'templates',
      columns: const ['name'],
      where: 'owner_uid = ? AND deleted = 0',
      whereArgs: [ownerUid],
    );
    final existing = rows
        .map((row) => (row['name'] as String).trim().toLowerCase())
        .toSet();
    final normalized = base.toLowerCase();
    if (!existing.contains(normalized)) return base;
    var candidate = '$base (imported)';
    var number = 2;
    while (existing.contains(candidate.toLowerCase())) {
      candidate = '$base (imported $number)';
      number++;
    }
    return candidate;
  }

  Future<FormTemplate> duplicateTemplate(FormTemplate source) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final now = DateTime.now().toUtc().toIso8601String();
    String id;
    do {
      id = '${source.id}-copy-${DateTime.now().microsecondsSinceEpoch}';
    } while ((await db.query(
      'templates',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    )).isNotEmpty);

    await db.transaction((txn) async {
      await txn.insert('templates', {
        'id': id,
        'owner_uid': ownerUid,
        'name': '${source.name} (copy)',
        'current_version': 1,
        'updated_at': now,
        'sync_status': 'pending',
        'deleted': 0,
      });
      await txn.insert('template_versions', {
        'template_id': id,
        'owner_uid': ownerUid,
        'version': 1,
        'questions_json': jsonEncode(
          source.questions.map(_questionToMap).toList(),
        ),
      });
    });

    return (await getTemplate(id))!;
  }

  Future<FormTemplate> saveTemplate({
    required String id,
    required String name,
    required List<FormQuestion> questions,
  }) async {
    final ownerUid = _requireOwner();
    final existing = await getTemplate(id);
    if (existing != null) _requireTemplateEdit(existing);
    final templateName = await _validateName(name, excludeId: id);
    final db = await _database.database;
    if (existing == null) {
      return createTemplate(id: id, name: templateName, questions: questions);
    }

    final oldQuestions = existing.questions;
    final questionsChanged = !_sameQuestions(oldQuestions, questions);
    final recordCount = existing.recordCount ?? 0;
    final nextVersion = questionsChanged && recordCount > 0
        ? existing.version + 1
        : existing.version;
    final now = DateTime.now().toUtc().toIso8601String();

    await db.transaction((txn) async {
      await txn.update(
        'templates',
        {
          'name': templateName,
          'current_version': nextVersion,
          'updated_at': now,
          'sync_status': 'pending',
        },
        where: 'id = ? AND owner_uid = ?',
        whereArgs: [id, ownerUid],
      );
      await txn.insert('template_versions', {
        'template_id': id,
        'owner_uid': ownerUid,
        'version': nextVersion,
        'questions_json': jsonEncode(questions.map(_questionToMap).toList()),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });

    return (await getTemplate(id))!;
  }

  Future<FormTemplate?> renameTemplate({
    required String id,
    required String name,
  }) async {
    final ownerUid = _requireOwner();
    final existing = await getTemplate(id);
    if (existing != null) _requireTemplateEdit(existing);
    final templateName = await _validateName(name, excludeId: id);
    final db = await _database.database;
    final changed = await db.update(
      'templates',
      {
        'name': templateName,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'sync_status': SyncStatus.pending.name,
      },
      where: 'id = ? AND owner_uid = ? AND deleted = 0',
      whereArgs: [id, ownerUid],
    );
    if (changed == 0) return null;
    return getTemplate(id);
  }

  Future<bool> deleteTemplate(String id) async {
    final ownerUid = _requireOwner();
    final existing = await getTemplate(id);
    if (existing != null) _requireTemplateEdit(existing);
    final db = await _database.database;
    final now = DateTime.now().toUtc().toIso8601String();
    var deleted = false;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'templates',
        columns: const ['id'],
        where: 'id = ? AND owner_uid = ? AND deleted = 0',
        whereArgs: [id, ownerUid],
        limit: 1,
      );
      if (rows.isEmpty) return;
      deleted = true;

      await txn.update(
        'templates',
        {
          'deleted': 1,
          'sync_status': SyncStatus.pending.name,
          'updated_at': now,
        },
        where: 'id = ? AND owner_uid = ?',
        whereArgs: [id, ownerUid],
      );
      await txn.update(
        'records',
        {
          'deleted': 1,
          'sync_status': SyncStatus.pending.name,
          'updated_at': now,
        },
        where: 'template_id = ? AND owner_uid = ? AND deleted = 0',
        whereArgs: [id, ownerUid],
      );
      await txn.delete(
        'record_drafts',
        where: 'template_id = ? AND owner_uid = ?',
        whereArgs: [id, ownerUid],
      );
    });
    return deleted;
  }

  Future<String> _validateName(String name, {String? excludeId}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const TemplateNameException('Enter a template name.');
    }
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final rows = await db.query(
      'templates',
      columns: const ['id', 'name'],
      where: 'owner_uid = ? AND deleted = 0',
      whereArgs: [ownerUid],
    );
    final normalized = trimmed.toLowerCase();
    for (final row in rows) {
      if (row['id'] == excludeId) continue;
      final existing = (row['name'] as String).trim().toLowerCase();
      if (existing == normalized) {
        throw const TemplateNameException(
          'A template with this name already exists.',
        );
      }
    }
    return trimmed;
  }

  bool _sameQuestions(List<FormQuestion> first, List<FormQuestion> second) {
    if (first.length != second.length) return false;
    for (var i = 0; i < first.length; i++) {
      final a = first[i];
      final b = second[i];
      if (a.id != b.id ||
          a.label != b.label ||
          a.type != b.type ||
          a.required != b.required ||
          a.min != b.min ||
          a.max != b.max ||
          !_sameStringList(a.options, b.options)) {
        return false;
      }
    }
    return true;
  }

  bool _sameStringList(List<String> first, List<String> second) {
    if (first.length != second.length) return false;
    for (var i = 0; i < first.length; i++) {
      if (first[i] != second[i]) return false;
    }
    return true;
  }

  String _requireOwner() {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) {
      throw StateError('A signed-in user is required for template changes.');
    }
    return ownerUid;
  }

  bool _canEditTemplate(FormTemplate template) =>
      !template.isShared || template.shareRole == 'lead';

  void _requireTemplateEdit(FormTemplate template) {
    if (!_canEditTemplate(template)) {
      throw const PermissionDeniedException(
        'Only the team lead can change this template.',
      );
    }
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

  FormQuestion _questionFromMap(Map<String, dynamic> map) {
    final type = QuestionType.values.firstWhere(
      (value) => value.name == map['type'],
      orElse: () => QuestionType.shortText,
    );
    final rawOptions = map['options'];
    return FormQuestion(
      id: map['id'] as String,
      label: map['label'] as String,
      type: type,
      required: map['required'] == true,
      options: rawOptions is List
          ? rawOptions.map((item) => item.toString()).toList()
          : const [],
      min: map['min'] is num ? map['min'] as num : null,
      max: map['max'] is num ? map['max'] as num : null,
    );
  }
}
