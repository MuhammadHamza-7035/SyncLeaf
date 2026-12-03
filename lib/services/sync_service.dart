import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/repositories/record_repository.dart';
import '../data/repositories/template_repository.dart';
import '../models/form_question.dart';
import '../models/form_record.dart';

class SyncReport {
  const SyncReport({
    required this.attempted,
    required this.succeeded,
    required this.failed,
    this.deferred = 0,
  });

  final int attempted;
  final int succeeded;
  final int failed;
  final int deferred;
}

class SyncService {
  SyncService({
    this._firestore,
    RecordRepository? recordRepository,
    TemplateRepository? templateRepository,
  }) : _records = recordRepository ?? RecordRepository(),
       _templates = templateRepository ?? TemplateRepository();

  FirebaseFirestore? _firestore;
  FirebaseFirestore get _firestoreInstance =>
      _firestore ??= FirebaseFirestore.instance;
  final RecordRepository _records;
  final TemplateRepository _templates;
  static const _writeTimeout = Duration(seconds: 15);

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

    final templates = await _templates.getSyncItems();
    for (final template in templates) {
      attempted++;
      try {
        final templateReference = _firestoreInstance
            .collection('users')
            .doc(uid)
            .collection('templates')
            .doc(template.id);

        if (template.deleted) {
          final cloudRecords = await _firestoreInstance
              .collection('users')
              .doc(uid)
              .collection('records')
              .where('templateId', isEqualTo: template.id)
              .get()
              .timeout(_writeTimeout);
          for (final document in cloudRecords.docs) {
            await document.reference.delete().timeout(_writeTimeout);
          }

          final cloudVersions = await templateReference
              .collection('versions')
              .get()
              .timeout(_writeTimeout);
          for (final document in cloudVersions.docs) {
            await document.reference.delete().timeout(_writeTimeout);
          }
          await templateReference.delete().timeout(_writeTimeout);
        } else {
          final versions = await _templates.getVersions(template.id);
          await templateReference
              .set({
                'id': template.id,
                'name': template.name,
                'currentVersion': template.currentVersion,
                'updatedAt': template.updatedAt,
                'deleted': false,
              })
              .timeout(_writeTimeout);

          for (final version in versions) {
            final questions = await _templates.getQuestions(
              template.id,
              version,
            );
            await templateReference
                .collection('versions')
                .doc('$version')
                .set({
                  'templateId': template.id,
                  'version': version,
                  'questions': questions.map(_questionToMap).toList(),
                })
                .timeout(_writeTimeout);
          }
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
      } catch (_) {
        failed++;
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
      final reference = _firestoreInstance
          .collection('users')
          .doc(uid)
          .collection('records')
          .doc(record.id);
      try {
        if (item.deleted) {
          await reference.delete().timeout(_writeTimeout);
        } else {
          await reference
              .set({
                'id': record.id,
                'templateId': record.templateId,
                'templateVersion': record.templateVersion,
                'answers': record.answers,
                'createdAt': record.createdAt.toUtc().toIso8601String(),
                'updatedAt': item.updatedAt,
                'deleted': false,
              })
              .timeout(_writeTimeout);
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
      } catch (_) {
        failed++;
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
    );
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
