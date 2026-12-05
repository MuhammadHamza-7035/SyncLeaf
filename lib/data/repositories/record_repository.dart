import 'dart:convert';

import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../models/form_question.dart';
import '../../models/form_record.dart';
import '../../services/restore_service.dart';
import '../local/app_database.dart';
import 'permission_exception.dart';

export 'permission_exception.dart';

class RecordDetails {
  const RecordDetails({required this.record, required this.questions});

  final FormRecord record;
  final List<FormQuestion> questions;
}

class RecordSyncItem {
  const RecordSyncItem({
    required this.record,
    required this.updatedAt,
    required this.deleted,
    required this.title,
  });

  final FormRecord record;
  final String updatedAt;
  final bool deleted;
  final String title;
}

class CloudRecordRestoreResult {
  const CloudRecordRestoreResult({
    required this.restored,
    required this.skipped,
    this.restoredIds = const {},
  });

  final int restored;
  final int skipped;
  final Set<String> restoredIds;
}

class RecordRepository {
  RecordRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  /// Records the active user may upload: their own records, plus every record
  /// of a template where they are the lead (so the lead can tombstone another
  /// member's record). A NULL author counts as the active user for personal
  /// rows created before the author columns existed.
  static const _uploadableRecordFilter =
      '(author_uid = ? OR (author_uid IS NULL AND is_shared = 0) '
      'OR template_id IN (SELECT id FROM templates '
      'WHERE owner_uid = ? AND is_shared = 1 AND share_role = ?))';

  /// Upserts cloud records as synced after their templates exist locally.
  ///
  /// Local-only rows and pending or failed rows always win. Records whose
  /// template does not exist locally are skipped and counted. No row is ever
  /// deleted and `deleted` is never set to 1.
  Future<CloudRecordRestoreResult> restoreFromCloud(
    String uid,
    List<CloudRecord> records,
  ) async {
    final db = await _database.database;
    var restored = 0;
    var skipped = 0;
    final restoredIds = <String>{};

    for (final record in records) {
      // Limitation: cloud tombstones are not applied, so a remote deletion is
      // not removed from this device.
      if (record.deleted) {
        skipped++;
        continue;
      }

      var didRestore = false;
      await db.transaction((txn) async {
        final existing = await txn.query(
          'records',
          columns: const ['owner_uid', 'sync_status'],
          where: 'id = ?',
          whereArgs: [record.id],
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

        final templateRows = await txn.query(
          'templates',
          columns: const ['id'],
          where: 'id = ? AND owner_uid = ? AND deleted = 0',
          whereArgs: [record.templateId, uid],
          limit: 1,
        );
        if (templateRows.isEmpty) return;

        final values = <String, Object?>{
          'template_id': record.templateId,
          'owner_uid': uid,
          'template_version': record.templateVersion,
          'answers_json': jsonEncode(record.answers),
          'created_at': normaliseCloudTimestamp(record.createdAt),
          'updated_at': normaliseCloudTimestamp(record.updatedAt),
          'sync_status': SyncStatus.synced.name,
          'deleted': 0,
        };
        if (existing.isEmpty) {
          await txn.insert('records', {'id': record.id, ...values});
        } else {
          await txn.update(
            'records',
            values,
            where: 'id = ? AND owner_uid = ?',
            whereArgs: [record.id, uid],
          );
        }
        didRestore = true;
      });

      if (didRestore) {
        restored++;
        restoredIds.add(record.id);
      } else {
        skipped++;
      }
    }

    return CloudRecordRestoreResult(
      restored: restored,
      skipped: skipped,
      restoredIds: restoredIds,
    );
  }

  /// Applies the records of one shared template.
  ///
  /// Pending and failed local rows always win. A cloud tombstone is applied
  /// only to a synced local row; a pending row keeps its answers. Records whose
  /// template is not available locally are skipped.
  Future<CloudRecordRestoreResult> pullSharedRecords(
    String uid,
    List<SharedCloudRecord> records,
  ) async {
    final db = await _database.database;
    var restored = 0;
    var skipped = 0;
    final restoredIds = <String>{};

    for (final record in records) {
      var didApply = false;
      await db.transaction((txn) async {
        final existing = await txn.query(
          'records',
          columns: const ['owner_uid', 'sync_status'],
          where: 'id = ?',
          whereArgs: [record.id],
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

        final templateRows = await txn.query(
          'templates',
          columns: const ['id'],
          where: 'id = ? AND owner_uid = ? AND deleted = 0',
          whereArgs: [record.templateId, uid],
          limit: 1,
        );
        if (templateRows.isEmpty) return;

        if (record.deleted) {
          if (existing.isEmpty) return;
          await txn.update(
            'records',
            {
              'deleted': 1,
              'sync_status': SyncStatus.synced.name,
              'updated_at': normaliseCloudTimestamp(record.updatedAt),
            },
            where: 'id = ? AND owner_uid = ?',
            whereArgs: [record.id, uid],
          );
          didApply = true;
          return;
        }

        final values = <String, Object?>{
          'template_id': record.templateId,
          'owner_uid': uid,
          'template_version': record.templateVersion,
          'answers_json': jsonEncode(record.answers),
          'created_at': normaliseCloudTimestamp(record.createdAt),
          'updated_at': normaliseCloudTimestamp(record.updatedAt),
          'sync_status': SyncStatus.synced.name,
          'deleted': 0,
          'author_uid': record.authorUid,
          'author_name': record.authorName,
          'is_shared': 1,
        };
        if (existing.isEmpty) {
          await txn.insert('records', {'id': record.id, ...values});
        } else {
          await txn.update(
            'records',
            values,
            where: 'id = ? AND owner_uid = ?',
            whereArgs: [record.id, uid],
          );
        }
        didApply = true;
      });

      if (didApply) {
        restored++;
        restoredIds.add(record.id);
      } else {
        skipped++;
      }
    }

    return CloudRecordRestoreResult(
      restored: restored,
      skipped: skipped,
      restoredIds: restoredIds,
    );
  }

  Future<int?> getCurrentTemplateVersion(String templateId) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return null;
    final db = await _database.database;
    final rows = await db.query(
      'templates',
      columns: const ['current_version'],
      where: 'id = ? AND owner_uid = ? AND deleted = 0',
      whereArgs: [templateId, ownerUid],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['current_version'] as int;
  }

  Future<List<FormQuestion>> getQuestions(
    String templateId,
    int version,
  ) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const [];
    final db = await _database.database;
    final rows = await db.query(
      'template_versions',
      columns: const ['questions_json'],
      where: 'template_id = ? AND owner_uid = ? AND version = ?',
      whereArgs: [templateId, ownerUid, version],
      limit: 1,
    );
    if (rows.isEmpty) return const [];

    final jsonValue = jsonDecode(rows.first['questions_json'] as String);
    if (jsonValue is! List) return const [];
    return jsonValue
        .whereType<Map>()
        .map((item) => _questionFromMap(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<FormRecord>> getRecords(String templateId) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const [];
    final db = await _database.database;
    final rows = await db.query(
      'records',
      where: 'template_id = ? AND owner_uid = ? AND deleted = 0',
      whereArgs: [templateId, ownerUid],
      orderBy: 'created_at DESC',
    );
    return rows.map(_recordFromRow).toList();
  }

  Future<FormRecord?> getRecord(String templateId, String recordId) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return null;
    final db = await _database.database;
    final rows = await db.query(
      'records',
      where: 'template_id = ? AND owner_uid = ? AND id = ? AND deleted = 0',
      whereArgs: [templateId, ownerUid, recordId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _recordFromRow(rows.first);
  }

  Future<RecordDetails?> getRecordDetails(
    String templateId,
    String recordId,
  ) async {
    final record = await getRecord(templateId, recordId);
    if (record == null) return null;
    final questions = await getQuestions(
      record.templateId,
      record.templateVersion,
    );
    return RecordDetails(record: record, questions: questions);
  }

  Future<Map<String, Object?>?> getDraft(String templateId) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return null;
    final db = await _database.database;
    final rows = await db.query(
      'record_drafts',
      columns: const ['answers_json'],
      where: 'template_id = ? AND owner_uid = ?',
      whereArgs: [templateId, ownerUid],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final decoded = jsonDecode(rows.first['answers_json'] as String);
    if (decoded is! Map) return null;
    return Map<String, Object?>.from(decoded);
  }

  Future<void> saveDraft(
    String templateId,
    Map<String, Object?> answers,
  ) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    await db.insert('record_drafts', {
      'template_id': templateId,
      'owner_uid': ownerUid,
      'answers_json': jsonEncode(answers),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> clearDraft(String templateId) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return;
    final db = await _database.database;
    await db.delete(
      'record_drafts',
      where: 'template_id = ? AND owner_uid = ?',
      whereArgs: [templateId, ownerUid],
    );
  }

  Future<FormRecord> createRecord({
    required String id,
    required String templateId,
    required int templateVersion,
    required Map<String, Object?> answers,
  }) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final sharing = await _templateSharing(templateId, ownerUid);
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert('records', {
        'id': id,
        'template_id': templateId,
        'owner_uid': ownerUid,
        'template_version': templateVersion,
        'answers_json': jsonEncode(answers),
        'created_at': now,
        'updated_at': now,
        'sync_status': SyncStatus.pending.name,
        'deleted': 0,
        'author_uid': ownerUid,
        'author_name': _database.ownerDisplayName,
        'is_shared': sharing.isShared ? 1 : 0,
      });
      await txn.delete(
        'record_drafts',
        where: 'template_id = ? AND owner_uid = ?',
        whereArgs: [templateId, ownerUid],
      );
    });
    return (await getRecord(templateId, id))!;
  }

  Future<FormRecord> updateRecord({
    required String templateId,
    required String recordId,
    required Map<String, Object?> answers,
  }) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final record = await getRecord(templateId, recordId);
    if (record == null) throw StateError('Record not found.');

    final sharing = await _templateSharing(templateId, ownerUid);
    if (sharing.isShared) {
      final authorUid = record.authorUid;
      if (authorUid != null && authorUid != ownerUid) {
        throw const PermissionDeniedException(
          'Only the author can edit this record.',
        );
      }
    }

    await db.update(
      'records',
      {
        'answers_json': jsonEncode(answers),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'sync_status': SyncStatus.pending.name,
      },
      where: 'template_id = ? AND owner_uid = ? AND id = ? AND deleted = 0',
      whereArgs: [templateId, ownerUid, recordId],
    );
    return (await getRecord(templateId, recordId))!;
  }

  Future<void> deleteRecord(String templateId, String recordId) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final rows = await db.query(
      'records',
      columns: const ['author_uid'],
      where: 'template_id = ? AND owner_uid = ? AND id = ? AND deleted = 0',
      whereArgs: [templateId, ownerUid, recordId],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final sharing = await _templateSharing(templateId, ownerUid);
    if (sharing.isShared) {
      final authorUid = rows.first['author_uid'] as String?;
      final canDelete =
          authorUid == null ||
          authorUid == ownerUid ||
          sharing.shareRole == 'lead';
      if (!canDelete) {
        throw const PermissionDeniedException(
          'Only the author or the team lead can delete this record.',
        );
      }
    }

    await db.update(
      'records',
      {
        'deleted': 1,
        'sync_status': SyncStatus.pending.name,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'template_id = ? AND owner_uid = ? AND id = ? AND deleted = 0',
      whereArgs: [templateId, ownerUid, recordId],
    );
  }

  Future<List<RecordSyncItem>> getSyncItems({bool includeAll = false}) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const [];
    final db = await _database.database;
    final conditions = <String>['owner_uid = ?', _uploadableRecordFilter];
    final args = <Object?>[ownerUid, ownerUid, ownerUid, 'lead'];
    if (!includeAll) {
      conditions.add('sync_status IN (?, ?)');
      args.addAll([SyncStatus.pending.name, SyncStatus.failed.name]);
    }
    final rows = await db.query(
      'records',
      where: conditions.join(' AND '),
      whereArgs: args,
      orderBy: 'created_at ASC',
    );
    final items = <RecordSyncItem>[];
    for (final row in rows) {
      final record = _recordFromRow(row);
      items.add(
        RecordSyncItem(
          record: record,
          updatedAt: row['updated_at'] as String,
          deleted: row['deleted'] == 1,
          title: await getTitle(record),
        ),
      );
    }
    return items;
  }

  Future<bool> setSyncStatus(
    String id,
    SyncStatus status, {
    required String expectedUpdatedAt,
  }) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final changed = await db.update(
      'records',
      {'sync_status': status.name},
      where: 'id = ? AND owner_uid = ? AND updated_at = ?',
      whereArgs: [id, ownerUid, expectedUpdatedAt],
    );
    return changed > 0;
  }

  Future<void> markTemplatePending(String templateId) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    await db.update(
      'records',
      {'sync_status': SyncStatus.pending.name},
      where: 'template_id = ? AND owner_uid = ?',
      whereArgs: [templateId, ownerUid],
    );
  }

  Future<void> markAllPending({Set<String> excludeIds = const {}}) async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final conditions = <String>['owner_uid = ?', _uploadableRecordFilter];
    final args = <Object?>[ownerUid, ownerUid, ownerUid, 'lead'];
    if (excludeIds.isNotEmpty) {
      final excluded = excludeIds.toList(growable: false);
      final placeholders = List.filled(excluded.length, '?').join(', ');
      conditions.add('id NOT IN ($placeholders)');
      args.addAll(excluded);
    }
    await db.update(
      'records',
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
      'SELECT sync_status, COUNT(*) AS count FROM records '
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
      'SELECT COUNT(*) AS count FROM records '
      'WHERE owner_uid = ? AND sync_status = ?',
      [ownerUid, SyncStatus.pending.name],
    );
    return (rows.first['count'] as num?)?.toInt() ?? 0;
  }

  String _requireOwner() {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) {
      throw StateError('A signed-in user is required for record changes.');
    }
    return ownerUid;
  }

  Future<({bool isShared, String? shareRole})> _templateSharing(
    String templateId,
    String ownerUid,
  ) async {
    final db = await _database.database;
    final rows = await db.query(
      'templates',
      columns: const ['is_shared', 'share_role'],
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [templateId, ownerUid],
      limit: 1,
    );
    if (rows.isEmpty) return (isShared: false, shareRole: null);
    return (
      isShared: rows.first['is_shared'] == 1,
      shareRole: rows.first['share_role'] as String?,
    );
  }

  Future<String> getTitle(FormRecord record) async {
    final questions = await getQuestions(
      record.templateId,
      record.templateVersion,
    );
    for (final question in questions) {
      if (question.type != QuestionType.shortText) continue;
      final value = record.answers[question.id]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return 'Untitled record';
  }

  FormRecord _recordFromRow(Map<String, Object?> row) {
    final rawAnswers = jsonDecode(row['answers_json'] as String);
    final answers = rawAnswers is Map
        ? Map<String, Object?>.from(rawAnswers)
        : <String, Object?>{};
    final status = SyncStatus.values.firstWhere(
      (value) => value.name == row['sync_status'],
      orElse: () => SyncStatus.pending,
    );
    return FormRecord(
      id: row['id'] as String,
      templateId: row['template_id'] as String,
      templateVersion: row['template_version'] as int,
      answers: answers,
      createdAt: DateTime.parse(row['created_at'] as String),
      syncStatus: status,
      authorUid: row['author_uid'] as String?,
      authorName: row['author_name'] as String?,
      isShared: row['is_shared'] == 1,
    );
  }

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
