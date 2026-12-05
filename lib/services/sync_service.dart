import '../data/repositories/record_repository.dart';
import '../data/repositories/template_repository.dart';
import '../models/form_question.dart';
import '../models/form_record.dart';
import 'sync_writer.dart';

export 'sync_writer.dart';

class SyncReport {
  const SyncReport({
    required this.attempted,
    required this.succeeded,
    required this.failed,
    this.deferred = 0,
    this.failureMessage,
  });

  final int attempted;
  final int succeeded;
  final int failed;
  final int deferred;

  /// A short, user-facing reason for the first failure of this upload, for
  /// example a permission denied after being removed from a team.
  final String? failureMessage;
}

class SyncService {
  SyncService({
    SyncWriter? writer,
    RecordRepository? recordRepository,
    TemplateRepository? templateRepository,
  }) : _writer = writer ?? FirestoreSyncWriter(),
       _records = recordRepository ?? RecordRepository(),
       _templates = templateRepository ?? TemplateRepository();

  final SyncWriter _writer;
  final RecordRepository _records;
  final TemplateRepository _templates;
  static const _writeTimeout = Duration(seconds: 15);
  static const _permissionMessage =
      'Permission denied. You may have been removed from this team.';
  static const _genericMessage =
      'Some changes could not be uploaded. Retry when connected.';

  Future<void> queueAllLocalData({
    Set<String> excludeTemplateIds = const {},
    Set<String> excludeRecordIds = const {},
  }) async {
    await _templates.markAllPending(excludeIds: excludeTemplateIds);
    await _records.markAllPending(excludeIds: excludeRecordIds);
  }

  Future<SyncReport> uploadPending(String uid) async {
    var attempted = 0;
    var succeeded = 0;
    var failed = 0;
    var deferred = 0;
    String? failureMessage;

    final templates = await _templates.getSyncItems();
    for (final template in templates) {
      // A member's shared template is a read-only copy and is never uploaded.
      if (template.isShared && template.shareRole != 'lead') continue;
      attempted++;
      try {
        if (template.isShared) {
          await _uploadSharedTemplate(uid, template);
        } else {
          await _uploadPersonalTemplate(uid, template);
        }
        final current = await _templates.setSyncStatus(
          template.id,
          SyncStatus.synced,
          expectedUpdatedAt: template.updatedAt,
        );
        if (current) {
          succeeded++;
        } else {
          deferred++;
        }
      } on SyncDocumentNotFoundException {
        // Nothing left in the cloud to tombstone; the local change is done.
        final current = await _templates.setSyncStatus(
          template.id,
          SyncStatus.synced,
          expectedUpdatedAt: template.updatedAt,
        );
        if (current) {
          succeeded++;
        } else {
          deferred++;
        }
      } on SyncPermissionDeniedException {
        failed++;
        failureMessage ??= _permissionMessage;
        await _templates.setSyncStatus(
          template.id,
          SyncStatus.failed,
          expectedUpdatedAt: template.updatedAt,
        );
      } catch (_) {
        failed++;
        failureMessage ??= _genericMessage;
        await _templates.setSyncStatus(
          template.id,
          SyncStatus.failed,
          expectedUpdatedAt: template.updatedAt,
        );
      }
    }

    final records = await _records.getSyncItems();
    for (final item in records) {
      attempted++;
      final record = item.record;
      if (record.isShared && !item.deleted && record.authorUid != uid) {
        // Only the author edits a live shared record. The lead uploads only
        // tombstones for other people's records, so a first-sync queue of a
        // synced member record is cleared without writing.
        final current = await _records.setSyncStatus(
          record.id,
          SyncStatus.synced,
          expectedUpdatedAt: item.updatedAt,
        );
        if (current) {
          succeeded++;
        } else {
          deferred++;
        }
        continue;
      }
      try {
        if (record.isShared) {
          await _uploadSharedRecord(uid, record, deleted: item.deleted);
        } else {
          await _uploadPersonalRecord(
            uid,
            record,
            item.updatedAt,
            deleted: item.deleted,
          );
        }
        final current = await _records.setSyncStatus(
          record.id,
          SyncStatus.synced,
          expectedUpdatedAt: item.updatedAt,
        );
        if (current) {
          succeeded++;
        } else {
          deferred++;
        }
      } on SyncDocumentNotFoundException {
        // A shared tombstone for a record the cloud never had: nothing to do.
        final current = await _records.setSyncStatus(
          record.id,
          SyncStatus.synced,
          expectedUpdatedAt: item.updatedAt,
        );
        if (current) {
          succeeded++;
        } else {
          deferred++;
        }
      } on SyncPermissionDeniedException {
        failed++;
        failureMessage ??= _permissionMessage;
        await _records.setSyncStatus(
          record.id,
          SyncStatus.failed,
          expectedUpdatedAt: item.updatedAt,
        );
      } catch (_) {
        failed++;
        failureMessage ??= _genericMessage;
        await _records.setSyncStatus(
          record.id,
          SyncStatus.failed,
          expectedUpdatedAt: item.updatedAt,
        );
      }
    }

    return SyncReport(
      attempted: attempted,
      succeeded: succeeded,
      failed: failed,
      deferred: deferred,
      failureMessage: failureMessage,
    );
  }

  Future<void> _uploadPersonalTemplate(
    String uid,
    TemplateSyncItem template,
  ) async {
    final templatePath = 'users/$uid/templates/${template.id}';
    if (template.deleted) {
      final cloudRecordIds = await _writer
          .queryDocumentIds('users/$uid/records', 'templateId', template.id)
          .timeout(_writeTimeout);
      for (final id in cloudRecordIds) {
        await _writer
            .deleteDocument('users/$uid/records/$id')
            .timeout(_writeTimeout);
      }

      final cloudVersionIds = await _writer
          .listDocumentIds('$templatePath/versions')
          .timeout(_writeTimeout);
      for (final id in cloudVersionIds) {
        await _writer
            .deleteDocument('$templatePath/versions/$id')
            .timeout(_writeTimeout);
      }
      await _writer.deleteDocument(templatePath).timeout(_writeTimeout);
      return;
    }

    await _writer
        .setDocument(templatePath, {
          'id': template.id,
          'name': template.name,
          'currentVersion': template.currentVersion,
          'updatedAt': template.updatedAt,
          'deleted': false,
        })
        .timeout(_writeTimeout);

    final versions = await _templates.getVersions(template.id);
    for (final version in versions) {
      final questions = await _templates.getQuestions(template.id, version);
      await _writer
          .setDocument('$templatePath/versions/$version', {
            'templateId': template.id,
            'version': version,
            'questions': questions.map(_questionToMap).toList(),
          })
          .timeout(_writeTimeout);
    }
  }

  /// The lead publishes the template and every version, including a new
  /// version created since the last sync.
  Future<void> _uploadSharedTemplate(
    String uid,
    TemplateSyncItem template,
  ) async {
    final templatePath = 'shared_templates/${template.id}';
    if (template.deleted) {
      // Shared deletes are tombstones, never document deletes.
      await _writer
          .updateDocument(templatePath, {
            'deleted': true,
            'updatedAt': serverTimestamp,
          })
          .timeout(_writeTimeout);
      return;
    }

    await _writer
        .setDocument(templatePath, {
          'ownerUid': uid,
          'name': template.name,
          'currentVersion': template.currentVersion,
          'updatedAt': serverTimestamp,
          'deleted': false,
        }, merge: true)
        .timeout(_writeTimeout);

    final versions = await _templates.getVersions(template.id);
    for (final version in versions) {
      final questions = await _templates.getQuestions(template.id, version);
      await _writer
          .setDocument('$templatePath/versions/$version', {
            'version': version,
            'questions': questions.map(_questionToMap).toList(),
            'createdAt': serverTimestamp,
          }, merge: true)
          .timeout(_writeTimeout);
    }
  }

  Future<void> _uploadPersonalRecord(
    String uid,
    FormRecord record,
    String updatedAt, {
    required bool deleted,
  }) async {
    final recordPath = 'users/$uid/records/${record.id}';
    if (deleted) {
      await _writer.deleteDocument(recordPath).timeout(_writeTimeout);
      return;
    }
    await _writer
        .setDocument(recordPath, {
          'id': record.id,
          'templateId': record.templateId,
          'templateVersion': record.templateVersion,
          'answers': record.answers,
          'createdAt': record.createdAt.toUtc().toIso8601String(),
          'updatedAt': updatedAt,
          'deleted': false,
        })
        .timeout(_writeTimeout);
  }

  Future<void> _uploadSharedRecord(
    String uid,
    FormRecord record, {
    required bool deleted,
  }) async {
    final recordPath =
        'shared_templates/${record.templateId}/records/${record.id}';
    if (deleted) {
      // A tombstone: only the delete flag and the server timestamp change, so
      // the lead may also tombstone another member's record.
      await _writer
          .updateDocument(recordPath, {
            'deleted': true,
            'updatedAt': serverTimestamp,
          })
          .timeout(_writeTimeout);
      return;
    }

    await _writer
        .setDocument(recordPath, {
          'id': record.id,
          'templateId': record.templateId,
          'templateVersion': record.templateVersion,
          'answers': record.answers,
          'authorUid': record.authorUid ?? uid,
          'authorName': _authorName(record, uid),
          'createdAt': record.createdAt.toUtc().toIso8601String(),
          'updatedAt': serverTimestamp,
          'deleted': false,
        })
        .timeout(_writeTimeout);
  }

  String _authorName(FormRecord record, String uid) {
    final name = record.authorName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final author = record.authorUid?.trim();
    if (author != null && author.isNotEmpty) return author;
    return uid;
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
