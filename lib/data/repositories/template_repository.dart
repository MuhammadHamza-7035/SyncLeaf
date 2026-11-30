import 'dart:convert';

import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../models/form_question.dart';
import '../../models/form_record.dart';
import '../../models/form_template.dart';
import '../local/app_database.dart';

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
  });

  final String id;
  final String name;
  final int currentVersion;
  final String updatedAt;
  final bool deleted;
  final SyncStatus status;
}

class TemplateRepository {
  TemplateRepository({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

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
    );
  }

  Future<List<TemplateSyncItem>> getSyncItems({bool includeAll = false}) async {
    final ownerUid = _database.ownerUid;
    if (ownerUid == null) return const [];
    final db = await _database.database;
    final rows = await db.query(
      'templates',
      where: includeAll
          ? 'owner_uid = ?'
          : 'owner_uid = ? AND sync_status IN (?, ?)',
      whereArgs: includeAll
          ? [ownerUid]
          : [ownerUid, SyncStatus.pending.name, SyncStatus.failed.name],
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

  Future<void> markAllPending() async {
    final ownerUid = _requireOwner();
    final db = await _database.database;
    await db.update(
      'templates',
      {'sync_status': SyncStatus.pending.name},
      where: 'owner_uid = ?',
      whereArgs: [ownerUid],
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
    final templateName = await _validateName(name, excludeId: id);
    final ownerUid = _requireOwner();
    final db = await _database.database;
    final existing = await getTemplate(id);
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
    final templateName = await _validateName(name, excludeId: id);
    final ownerUid = _requireOwner();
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
