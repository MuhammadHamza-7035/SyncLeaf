import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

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
    this.sharedTemplates = 0,
    this.sharedRecords = 0,
    this.removedTeams = 0,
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

  /// Team data written by the shared pull that follows the personal restore.
  final int sharedTemplates;
  final int sharedRecords;
  final int removedTeams;

  String get summary {
    final base =
        'Restored $templates template${templates == 1 ? '' : 's'}, '
        '$records record${records == 1 ? '' : 's'}';
    if (sharedTemplates == 0 && sharedRecords == 0 && removedTeams == 0) {
      return base;
    }
    return '$base · $sharedTemplates team '
        'template${sharedTemplates == 1 ? '' : 's'}, '
        '$sharedRecords team record${sharedRecords == 1 ? '' : 's'}';
  }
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

/// A record inside `shared_templates/{templateId}/records`, including the
/// author fields that personal records do not use.
class SharedCloudRecord {
  const SharedCloudRecord({
    required this.id,
    required this.templateId,
    required this.templateVersion,
    required this.answers,
    required this.createdAt,
    required this.updatedAt,
    required this.deleted,
    this.authorUid,
    this.authorName,
  });

  final String id;
  final String templateId;
  final int templateVersion;
  final Map<String, Object?> answers;
  final String? authorUid;
  final String? authorName;
  final String createdAt;
  final String updatedAt;
  final bool deleted;
}

/// A member document below a shared template. Only the lead can read these.
class SharedCloudMember {
  const SharedCloudMember({
    required this.memberUid,
    required this.role,
    this.displayName,
    this.joinedAt,
  });

  final String memberUid;
  final String role;
  final String? displayName;
  final String? joinedAt;
}

class SharedCloudTemplate {
  const SharedCloudTemplate({
    required this.id,
    required this.ownerUid,
    required this.name,
    required this.currentVersion,
    required this.updatedAt,
    required this.deleted,
    required this.versions,
  });

  final String id;
  final String ownerUid;
  final String name;
  final int currentVersion;
  final String updatedAt;
  final bool deleted;
  final List<CloudTemplateVersion> versions;

  bool get usedFallbackVersion =>
      versions.isNotEmpty &&
      !versions.any((version) => version.version == currentVersion);

  int get effectiveVersion {
    if (versions.isEmpty) return currentVersion;
    if (!usedFallbackVersion) return currentVersion;
    return versions
        .map((version) => version.version)
        .reduce((first, second) => first > second ? first : second);
  }
}

/// One `users/{uid}/shared/{templateId}` entry with everything below it.
class SharedTeamPull {
  const SharedTeamPull({
    required this.templateId,
    this.template,
    this.records = const [],
    this.members = const [],
    this.removed = false,
  });

  const SharedTeamPull.removed({required this.templateId})
    : template = null,
      records = const [],
      members = const [],
      removed = true;

  final String templateId;
  final SharedCloudTemplate? template;
  final List<SharedCloudRecord> records;
  final List<SharedCloudMember> members;

  /// Permission denied for this team means the local copy must be removed.
  final bool removed;

  bool get isRemoved => removed || template == null;
}

/// Reads every team in a user's discovery index, including the nested template,
/// versions, records and (for the lead) members.
abstract class SharedCloudReader {
  Future<List<SharedTeamPull>> readSharedTeams(String uid);
}

/// Optional capability: remove a stale discovery index entry after a team is
/// deleted or access is denied.
abstract class SharedIndexCleaner {
  Future<void> deleteSharedIndex(String uid, String templateId);
}

/// Used when Firebase is not initialised (unit tests without a Firebase app).
class EmptySharedCloudReader implements SharedCloudReader {
  const EmptySharedCloudReader();

  @override
  Future<List<SharedTeamPull>> readSharedTeams(String uid) async => const [];
}

class FirestoreSharedCloudReader
    implements SharedCloudReader, SharedIndexCleaner {
  FirestoreSharedCloudReader({this._firestore});

  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _firestoreInstance =>
      _firestore ?? FirebaseFirestore.instance;

  static const _readTimeout = Duration(seconds: 15);

  @override
  Future<List<SharedTeamPull>> readSharedTeams(String uid) async {
    final index = await _firestoreInstance
        .collection('users')
        .doc(uid)
        .collection('shared')
        .get()
        .timeout(_readTimeout);

    final teams = <SharedTeamPull>[];
    for (final document in index.docs) {
      final data = document.data();
      final templateId =
          _asString(data['templateId']) ??
          (document.id.isEmpty ? null : document.id);
      if (templateId == null || templateId.isEmpty) continue;
      teams.add(await _readTeam(uid, templateId));
    }
    return teams;
  }

  Future<SharedTeamPull> _readTeam(String uid, String templateId) async {
    try {
      final templateReference = _firestoreInstance
          .collection('shared_templates')
          .doc(templateId);
      final templateSnapshot = await templateReference.get().timeout(
        _readTimeout,
      );
      if (!templateSnapshot.exists) {
        return SharedTeamPull.removed(templateId: templateId);
      }

      final data = templateSnapshot.data() ?? const <String, dynamic>{};
      final ownerUid = _asString(data['ownerUid']) ?? '';
      final isLead = ownerUid == uid;

      final versionSnapshot = await templateReference
          .collection('versions')
          .get()
          .timeout(_readTimeout);
      final versions =
          versionSnapshot.docs.map(_versionFromDocument).toList(growable: false)
            ..sort((first, second) => first.version.compareTo(second.version));

      final recordSnapshot = await templateReference
          .collection('records')
          .get()
          .timeout(_readTimeout);
      final records = recordSnapshot.docs
          .map((document) => _recordFromDocument(document, templateId))
          .toList(growable: false);

      final members = <SharedCloudMember>[];
      if (isLead) {
        final memberSnapshot = await templateReference
            .collection('members')
            .get()
            .timeout(_readTimeout);
        for (final document in memberSnapshot.docs) {
          final member = document.data();
          members.add(
            SharedCloudMember(
              memberUid: document.id,
              role: _asString(member['role']) ?? 'member',
              displayName: _asString(member['displayName']),
              joinedAt: member['joinedAt'] == null
                  ? null
                  : normaliseCloudTimestamp(member['joinedAt']),
            ),
          );
        }
      }

      return SharedTeamPull(
        templateId: templateId,
        template: SharedCloudTemplate(
          id: templateId,
          ownerUid: ownerUid,
          name: _asString(data['name']) ?? templateId,
          currentVersion: _asInt(data['currentVersion']) ?? 0,
          updatedAt: normaliseCloudTimestamp(data['updatedAt']),
          deleted: data['deleted'] == true,
          versions: versions,
        ),
        records: records,
        members: members,
      );
    } on FirebaseException catch (error) {
      if (_meansRemoved(error)) {
        return SharedTeamPull.removed(templateId: templateId);
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteSharedIndex(String uid, String templateId) async {
    await _firestoreInstance
        .collection('users')
        .doc(uid)
        .collection('shared')
        .doc(templateId)
        .delete()
        .timeout(_readTimeout);
  }

  bool _meansRemoved(FirebaseException error) =>
      error.code == 'permission-denied' || error.code == 'not-found';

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

  SharedCloudRecord _recordFromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
    String templateId,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    return SharedCloudRecord(
      id: _asString(data['id']) ?? document.id,
      templateId: _asString(data['templateId']) ?? templateId,
      templateVersion: _asInt(data['templateVersion']) ?? 0,
      answers: _asAnswers(data['answers']),
      authorUid: _asString(data['authorUid']),
      authorName: _asString(data['authorName']),
      createdAt: normaliseCloudTimestamp(data['createdAt']),
      updatedAt: normaliseCloudTimestamp(data['updatedAt']),
      deleted: data['deleted'] == true,
    );
  }

  FormQuestion _questionFromMap(Map<String, dynamic> map) {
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

class SharedPullReport {
  const SharedPullReport({
    this.templates = 0,
    this.records = 0,
    this.removedTemplates = 0,
    this.skippedTemplates = 0,
    this.skippedRecords = 0,
    this.restoredTemplateIds = const {},
    this.restoredRecordIds = const {},
  });

  final int templates;
  final int records;
  final int removedTemplates;
  final int skippedTemplates;
  final int skippedRecords;
  final Set<String> restoredTemplateIds;
  final Set<String> restoredRecordIds;
}

class CloudRestoreService {
  CloudRestoreService({
    CloudReader? reader,
    SharedCloudReader? sharedReader,
    TemplateRepository? templateRepository,
    RecordRepository? recordRepository,
  }) : _reader = reader ?? FirestoreCloudReader(),
       _sharedReader =
           sharedReader ??
           (reader is SharedCloudReader
               ? reader as SharedCloudReader
               : _defaultSharedCloudReader()),
       _templates = templateRepository ?? TemplateRepository(),
       _records = recordRepository ?? RecordRepository();

  final CloudReader _reader;
  final SharedCloudReader _sharedReader;
  final TemplateRepository _templates;
  final RecordRepository _records;

  /// Reads the user's cloud data and writes it to the local database.
  ///
  /// Local-only rows and pending or failed rows always win: nothing local is
  /// deleted and unsynced changes are never overwritten. The personal restore
  /// is followed by the shared/team pull.
  ///
  /// Limitation: drafts are device-local, so a device swap loses in-progress
  /// forms. Only saved templates and records are restored.
  Future<RestoreReport> restore(String uid) async {
    final templates = await _reader.readTemplates(uid);
    final templateResult = await _templates.restoreFromCloud(uid, templates);
    final records = await _reader.readRecords(uid);
    final recordResult = await _records.restoreFromCloud(uid, records);
    final sharedReport = await pullShared(uid);

    return RestoreReport(
      templates: templateResult.restored,
      records: recordResult.restored,
      skippedTemplates: templateResult.skipped,
      skippedRecords: recordResult.skipped,
      versionFallbacks: templates
          .where((template) => template.usedFallbackVersion)
          .length,
      restoredTemplateIds: {
        ...templateResult.restoredIds,
        ...sharedReport.restoredTemplateIds,
      },
      restoredRecordIds: {
        ...recordResult.restoredIds,
        ...sharedReport.restoredRecordIds,
      },
      sharedTemplates: sharedReport.templates,
      sharedRecords: sharedReport.records,
      removedTeams: sharedReport.removedTemplates,
    );
  }

  /// Downloads every team in the user's discovery index.
  ///
  /// Pending and failed rows are never overwritten, older local versions are
  /// kept, cloud tombstones only apply to synced rows, and a permission-denied
  /// team is removed locally and from the index. Network errors propagate so
  /// the whole pull fails and the restore gate stays closed.
  Future<SharedPullReport> pullShared(String uid) async {
    final teams = await _sharedReader.readSharedTeams(uid);
    var templates = 0;
    var records = 0;
    var removedTemplates = 0;
    var skippedTemplates = 0;
    var skippedRecords = 0;
    final restoredTemplateIds = <String>{};
    final restoredRecordIds = <String>{};

    for (final team in teams) {
      if (team.isRemoved) {
        final removed = await _templates.removeSharedTemplate(
          uid,
          team.templateId,
        );
        if (removed) {
          removedTemplates++;
          await _deleteSharedIndex(uid, team.templateId);
        } else {
          skippedTemplates++;
        }
        continue;
      }

      final template = team.template!;
      final role = template.ownerUid == uid ? 'lead' : 'member';
      final templateResult = await _templates.pullSharedTemplate(
        uid,
        template,
        role: role,
        members: team.members,
      );
      if (templateResult.cloudDeleted) {
        if (templateResult.removed) {
          removedTemplates++;
          await _deleteSharedIndex(uid, team.templateId);
        } else {
          skippedTemplates++;
        }
        continue;
      }
      if (templateResult.restored) {
        templates++;
        restoredTemplateIds.add(template.id);
      } else {
        skippedTemplates++;
      }

      final recordResult = await _records.pullSharedRecords(uid, team.records);
      records += recordResult.restored;
      skippedRecords += recordResult.skipped;
      restoredRecordIds.addAll(recordResult.restoredIds);
    }

    return SharedPullReport(
      templates: templates,
      records: records,
      removedTemplates: removedTemplates,
      skippedTemplates: skippedTemplates,
      skippedRecords: skippedRecords,
      restoredTemplateIds: restoredTemplateIds,
      restoredRecordIds: restoredRecordIds,
    );
  }

  /// Alias for [pullShared], so callers can say "upload first, then pull".
  Future<SharedPullReport> pull(String uid) => pullShared(uid);

  Future<void> _deleteSharedIndex(String uid, String templateId) async {
    final reader = _sharedReader;
    if (reader is! SharedIndexCleaner) return;
    await (reader as SharedIndexCleaner).deleteSharedIndex(uid, templateId);
  }
}

SharedCloudReader _defaultSharedCloudReader() {
  try {
    if (Firebase.apps.isEmpty) return const EmptySharedCloudReader();
  } catch (_) {
    return const EmptySharedCloudReader();
  }
  return FirestoreSharedCloudReader();
}
