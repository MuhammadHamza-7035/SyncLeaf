import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/repositories/record_repository.dart';
import '../data/repositories/template_repository.dart';
import '../models/form_question.dart';

/// Result of restoring cloud data onto this device.
class RestoreReport {
  const RestoreReport({
    required this.templates,
    required this.records,
    this.skippedTemplates = 0,
    this.skippedRecords = 0,
    this.versionFallbacks = 0,
    this.restoredTemplateIds = const {},
    this.restoredRecordIds = const {},
  });

  const RestoreReport.none() : this(templates: 0, records: 0);

  final int templates;
  final int records;
  final int skippedTemplates;
  final int skippedRecords;
  final int versionFallbacks;

  /// Rows written by this restore. They stay synced and are not queued again
  /// by the first-sync "upload everything" pass.
  final Set<String> restoredTemplateIds;
  final Set<String> restoredRecordIds;

  String get summary =>
      'Restored $templates template${templates == 1 ? '' : 's'}, '
      '$records record${records == 1 ? '' : 's'}';
}

class CloudTemplateVersion {
  const CloudTemplateVersion({
    required this.templateId,
    required this.version,
    required this.questions,
  });

  final String templateId;
  final int version;
  final List<FormQuestion> questions;
}

class CloudTemplate {
  const CloudTemplate({
    required this.id,
    required this.name,
    required this.currentVersion,
    required this.updatedAt,
    required this.deleted,
    required this.versions,
  });

  final String id;
  final String name;
  final int currentVersion;
  final String updatedAt;
  final bool deleted;
  final List<CloudTemplateVersion> versions;

  /// True when the document named by [currentVersion] was not found but at
  /// least one other version was.
  bool get usedFallbackVersion =>
      versions.isNotEmpty &&
      !versions.any((version) => version.version == currentVersion);

  /// The version to use locally. Falls back to the highest available version
  /// when the current version document is missing.
  int get effectiveVersion {
    if (versions.isEmpty) return currentVersion;
    if (!usedFallbackVersion) return currentVersion;
    return versions
        .map((version) => version.version)
        .reduce((first, second) => first > second ? first : second);
  }
}

class CloudRecord {
  const CloudRecord({
    required this.id,
    required this.templateId,
    required this.templateVersion,
    required this.answers,
    required this.createdAt,
    required this.updatedAt,
    required this.deleted,
  });

  final String id;
  final String templateId;
  final int templateVersion;
  final Map<String, Object?> answers;
  final String createdAt;
  final String updatedAt;
  final bool deleted;
}

/// Reads the cloud copy of a user's data.
abstract class CloudReader {
  Future<List<CloudTemplate>> readTemplates(String uid);

  Future<List<CloudRecord>> readRecords(String uid);
}

class FirestoreCloudReader implements CloudReader {
  FirestoreCloudReader({this._firestore});

  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _firestoreInstance =>
      _firestore ?? FirebaseFirestore.instance;

  static const _readTimeout = Duration(seconds: 15);

  @override
  Future<List<CloudTemplate>> readTemplates(String uid) async {
    final snapshot = await _firestoreInstance
        .collection('users')
        .doc(uid)
        .collection('templates')
        .get()
        .timeout(_readTimeout);

    final templates = <CloudTemplate>[];
    for (final document in snapshot.docs) {
      final data = document.data();
      final versionSnapshot = await document.reference
          .collection('versions')
          .get()
          .timeout(_readTimeout);
      final versions =
          versionSnapshot.docs.map(_versionFromDocument).toList(growable: false)
            ..sort((first, second) => first.version.compareTo(second.version));

      templates.add(
        CloudTemplate(
          id: _asString(data['id']) ?? document.id,
          name: _asString(data['name']) ?? document.id,
          currentVersion: _asInt(data['currentVersion']) ?? 0,
          updatedAt: normaliseCloudTimestamp(data['updatedAt']),
          deleted: data['deleted'] == true,
          versions: versions,
        ),
      );
    }
    return templates;
  }

  @override
  Future<List<CloudRecord>> readRecords(String uid) async {
    final snapshot = await _firestoreInstance
        .collection('users')
        .doc(uid)
        .collection('records')
        .get()
        .timeout(_readTimeout);

    return [
      for (final document in snapshot.docs)
        CloudRecord(
          id: _asString(document.data()['id']) ?? document.id,
          templateId: _asString(document.data()['templateId']) ?? '',
          templateVersion: _asInt(document.data()['templateVersion']) ?? 0,
          answers: _asAnswers(document.data()['answers']),
          createdAt: normaliseCloudTimestamp(document.data()['createdAt']),
          updatedAt: normaliseCloudTimestamp(document.data()['updatedAt']),
          deleted: document.data()['deleted'] == true,
        ),
    ];
  }

  CloudTemplateVersion _versionFromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final templateId =
        _asString(data['templateId']) ??
        document.reference.parent.parent?.id ??
        '';
    final rawQuestions = data['questions'];
    final questions = <FormQuestion>[];
    if (rawQuestions is List) {
      for (final item in rawQuestions) {
        if (item is! Map) continue;
        questions.add(_questionFromMap(Map<String, dynamic>.from(item)));
      }
    }
    return CloudTemplateVersion(
      templateId: templateId,
      version: _asInt(data['version']) ?? int.tryParse(document.id) ?? 0,
      questions: questions,
    );
  }

  FormQuestion _questionFromMap(Map<String, dynamic> map) {
    // Limitation: an older app restores an unknown QuestionType as shortText.
    final type = QuestionType.values.firstWhere(
      (value) => value.name == map['type'],
      orElse: () => QuestionType.shortText,
    );
    final rawOptions = map['options'];
    return FormQuestion(
      id: _asString(map['id']) ?? '',
      label: _asString(map['label']) ?? '',
      type: type,
      required: map['required'] == true,
      options: rawOptions is List
          ? rawOptions.map((option) => option.toString()).toList()
          : const [],
      min: map['min'] is num ? map['min'] as num : null,
      max: map['max'] is num ? map['max'] as num : null,
    );
  }

  Map<String, Object?> _asAnswers(Object? value) {
    if (value is Map) return Map<String, Object?>.from(value);
    return const {};
  }

  String? _asString(Object? value) => value is String ? value : null;

  int? _asInt(Object? value) => value is num ? value.toInt() : null;
}

/// Normalises a cloud timestamp into a UTC ISO 8601 string.
String normaliseCloudTimestamp(Object? value) {
  if (value is Timestamp) {
    return value.toDate().toUtc().toIso8601String();
  }
  if (value is DateTime) {
    return value.toUtc().toIso8601String();
  }
  if (value is String && value.isNotEmpty) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed.toUtc().toIso8601String();
    return value;
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true).toIso8601String();
}

class CloudRestoreService {
  CloudRestoreService({
    CloudReader? reader,
    TemplateRepository? templateRepository,
    RecordRepository? recordRepository,
  }) : _reader = reader ?? FirestoreCloudReader(),
       _templates = templateRepository ?? TemplateRepository(),
       _records = recordRepository ?? RecordRepository();

  final CloudReader _reader;
  final TemplateRepository _templates;
  final RecordRepository _records;

  /// Reads the user's cloud data and writes it to the local database.
  ///
  /// Local-only rows and pending or failed rows always win: nothing local is
  /// deleted and unsynced changes are never overwritten.
  ///
  /// Limitation: drafts are device-local, so a device swap loses in-progress
  /// forms. Only saved templates and records are restored.
  Future<RestoreReport> restore(String uid) async {
    final templates = await _reader.readTemplates(uid);
    final templateResult = await _templates.restoreFromCloud(uid, templates);
    final records = await _reader.readRecords(uid);
    final recordResult = await _records.restoreFromCloud(uid, records);

    return RestoreReport(
      templates: templateResult.restored,
      records: recordResult.restored,
      skippedTemplates: templateResult.skipped,
      skippedRecords: recordResult.skipped,
      versionFallbacks: templates
          .where((template) => template.usedFallbackVersion)
          .length,
      restoredTemplateIds: templateResult.restoredIds,
      restoredRecordIds: recordResult.restoredIds,
    );
  }
}
