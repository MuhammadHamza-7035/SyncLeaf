import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../data/local/app_database.dart';
import '../data/repositories/record_repository.dart';
import '../data/repositories/template_repository.dart';
import '../models/form_question.dart';
import '../models/team_invite.dart';
import '../models/team_member.dart';

class TeamServiceException implements Exception {
  const TeamServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Publishes a template to a team, manages its members and creates the
/// single-use invite codes they join with.
class TeamService {
  TeamService({
    this._firestore,
    AppDatabase? database,
    TemplateRepository? templateRepository,
    RecordRepository? recordRepository,
    Random? random,
    DateTime Function()? clock,
  }) : _database = database ?? AppDatabase.instance,
       _templates =
           templateRepository ?? TemplateRepository(database: database),
       _records = recordRepository ?? RecordRepository(database: database),
       _random = random ?? Random.secure(),
       _clock = clock ?? DateTime.now;

  static const String inviteAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const int inviteLength = 20;
  static const Duration inviteLifetime = Duration(days: 7);

  final FirebaseFirestore? _firestore;
  final AppDatabase _database;
  final TemplateRepository _templates;
  final RecordRepository _records;
  final Random _random;
  final DateTime Function() _clock;

  FirebaseFirestore get _firestoreInstance =>
      _firestore ?? FirebaseFirestore.instance;

  /// Publishes the local template, every version, the lead's member document
  /// and the lead's discovery index, then switches the local rows to shared.
  ///
  /// Records are only queued here; the team sync uploads them.
  Future<void> shareTemplate(String templateId) async {
    final uid = _requireUid();
    final template = await _templates.getTemplate(templateId);
    if (template == null) {
      throw const TeamServiceException('Template not found.');
    }
    if (template.isShared && template.shareRole != 'lead') {
      throw const TeamServiceException(
        'Only the team lead can share this template.',
      );
    }

    final versions = await _templates.getVersions(templateId);
    final templateReference = _firestoreInstance
        .collection('shared_templates')
        .doc(templateId);
    final alreadyShared = template.isShared && template.shareRole == 'lead';

    await templateReference.set({
      'ownerUid': uid,
      'name': template.name,
      'currentVersion': template.version,
      'updatedAt': FieldValue.serverTimestamp(),
      'deleted': false,
      if (!alreadyShared) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    for (final version in versions) {
      final questions = await _templates.getQuestions(templateId, version);
      await templateReference.collection('versions').doc('$version').set({
        'version': version,
        'questions': questions.map(_questionToMap).toList(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    final memberReference = templateReference.collection('members').doc(uid);
    final memberSnapshot = await memberReference.get();
    if (!memberSnapshot.exists) {
      await memberReference.set({
        'role': 'lead',
        'displayName': _displayName(uid),
        'joinedAt': FieldValue.serverTimestamp(),
      });
    }

    final indexReference = _firestoreInstance
        .collection('users')
        .doc(uid)
        .collection('shared')
        .doc(templateId);
    final indexSnapshot = await indexReference.get();
    if (!indexSnapshot.exists) {
      await indexReference.set({
        'templateId': templateId,
        'role': 'lead',
        'joinedAt': FieldValue.serverTimestamp(),
      });
    } else if (indexSnapshot.data()?['role'] != 'lead') {
      await indexReference.delete();
      await indexReference.set({
        'templateId': templateId,
        'role': 'lead',
        'joinedAt': FieldValue.serverTimestamp(),
      });
    }

    await _templates.setTemplateShared(templateId, 'lead', uid);
    await _records.markTemplatePending(templateId);
    await _upsertLocalMember(
      templateId: templateId,
      memberUid: uid,
      displayName: _displayName(uid),
      role: 'lead',
    );

    await _deletePersonalCloudCopy(uid, templateId);
  }

  /// Creates a single-use invite code that expires after seven days.
  Future<TeamInvite> createInvite(String templateId) async {
    final uid = _requireUid();
    final template = await _templates.getTemplate(templateId);
    if (template == null) {
      throw const TeamServiceException('Template not found.');
    }
    if (!template.isShared || template.shareRole != 'lead') {
      throw const TeamServiceException(
        'Share this template with your team first.',
      );
    }

    final db = await _database.database;
    String code;
    var attempts = 0;
    while (true) {
      code = _randomCode();
      final rows = await db.query(
        'team_invites',
        columns: const ['code'],
        where: 'code = ?',
        whereArgs: [code],
        limit: 1,
      );
      if (rows.isEmpty) break;
      attempts++;
      if (attempts >= 5) {
        throw const TeamServiceException(
          'Could not create a unique invite code. Try again.',
        );
      }
    }

    final now = _clock().toUtc();
    final expiresAt = now.add(inviteLifetime);
    final inviteReference = _firestoreInstance.collection('invites').doc(code);

    await inviteReference.set({
      'templateId': templateId,
      'ownerUid': uid,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(expiresAt),
      'usedBy': null,
      'usedAt': null,
    });

    final invite = TeamInvite(
      ownerUid: uid,
      templateId: templateId,
      code: code,
      createdAt: now,
      expiresAt: expiresAt,
    );
    try {
      await db.insert('team_invites', {
        'owner_uid': uid,
        'template_id': templateId,
        'code': code,
        'expires_at': expiresAt.toIso8601String(),
        'created_at': now.toIso8601String(),
      });
    } catch (_) {
      // Do not leave a cloud invite that this device cannot list or revoke.
      try {
        await inviteReference.delete();
      } catch (_) {
        // Best effort: the code will simply expire.
      }
      rethrow;
    }
    return invite;
  }

  /// Redeems a single-use invite code.
  ///
  /// Reads `invites/{code}`, then commits one batch that creates my member
  /// document, consumes the invite and adds the template to my discovery
  /// index. Returns the joined template id so the caller can pull it.
  Future<String> joinWithCode(String rawCode) async {
    final uid = _requireUid();
    final code = rawCode.trim().toUpperCase();
    if (!_isInviteCode(code)) {
      throw const TeamServiceException(
        'That invite code is not valid. Check all 20 characters and try again.',
      );
    }

    final inviteReference = _firestoreInstance.collection('invites').doc(code);
    DocumentSnapshot<Map<String, dynamic>> invite;
    try {
      invite = await inviteReference.get();
    } on FirebaseException catch (error) {
      if (_inviteWasUnavailable(error)) {
        throw const TeamServiceException(
          'This invite code is invalid, already used, or expired.',
        );
      }
      throw TeamServiceException(
        'Could not check the invite code. ${error.message ?? error.code}',
      );
    }

    if (!invite.exists) {
      throw const TeamServiceException(
        'That invite code is not valid. Check all 20 characters and try again.',
      );
    }

    final data = invite.data() ?? const <String, dynamic>{};
    final templateId = data['templateId'] is String
        ? data['templateId'] as String
        : '';
    if (templateId.isEmpty) {
      throw const TeamServiceException(
        'That invite code is not valid. Check all 20 characters and try again.',
      );
    }
    if (data['usedBy'] != null) {
      throw const TeamServiceException(
        'This invite code has already been used.',
      );
    }
    final expiresAt = data['expiresAt'];
    if (_isExpired(expiresAt)) {
      throw const TeamServiceException('This invite code has expired.');
    }

    final indexReference = _firestoreInstance
        .collection('users')
        .doc(uid)
        .collection('shared')
        .doc(templateId);
    final index = await indexReference.get();
    if (index.exists || await _hasLocalTeamCopy(uid, templateId)) {
      throw const TeamServiceException(
        'You are already a member of this team.',
      );
    }

    final memberReference = _firestoreInstance
        .collection('shared_templates')
        .doc(templateId)
        .collection('members')
        .doc(uid);

    try {
      final batch = _firestoreInstance.batch()
        ..set(memberReference, {
          'role': 'member',
          'displayName': _displayName(uid),
          'joinedAt': FieldValue.serverTimestamp(),
          'inviteCode': code,
        })
        ..update(inviteReference, {
          'usedBy': uid,
          'usedAt': FieldValue.serverTimestamp(),
        })
        ..set(indexReference, {
          'templateId': templateId,
          'role': 'member',
          'joinedAt': FieldValue.serverTimestamp(),
        });
      await batch.commit();
    } on FirebaseException catch (error) {
      if (error.code == 'already-exists') {
        throw const TeamServiceException(
          'You are already a member of this team.',
        );
      }
      if (error.code == 'permission-denied') {
        throw const TeamServiceException(
          'Could not join this team. The invite code may have just been used.',
        );
      }
      throw TeamServiceException(
        'Could not join this team. ${error.message ?? error.code}',
      );
    }

    return templateId;
  }

  bool _isInviteCode(String code) =>
      RegExp(r'^[A-HJ-NP-Z2-9]{20}$').hasMatch(code);

  bool _inviteWasUnavailable(FirebaseException error) =>
      error.code == 'permission-denied' || error.code == 'not-found';

  bool _isExpired(Object? value) {
    final now = _clock().toUtc();
    if (value is Timestamp) {
      return !value.toDate().toUtc().isAfter(now);
    }
    if (value is DateTime) {
      return !value.toUtc().isAfter(now);
    }
    return false;
  }

  Future<bool> _hasLocalTeamCopy(String uid, String templateId) async {
    final db = await _database.database;
    final rows = await db.query(
      'templates',
      columns: const ['id'],
      where: 'id = ? AND owner_uid = ? AND is_shared = 1',
      whereArgs: [templateId, uid],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<List<TeamMember>> listMembers(String templateId) async {
    final uid = _requireUid();
    final db = await _database.database;
    final rows = await db.query(
      'team_members',
      where: 'owner_uid = ? AND template_id = ?',
      whereArgs: [uid, templateId],
      orderBy: 'role ASC, updated_at ASC',
    );
    return [
      for (final row in rows)
        TeamMember(
          ownerUid: row['owner_uid'] as String,
          templateId: row['template_id'] as String,
          memberUid: row['member_uid'] as String,
          displayName: row['display_name'] as String?,
          role: row['role'] as String,
          updatedAt:
              DateTime.tryParse(row['updated_at'] as String) ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        ),
    ];
  }

  /// Removes a member and every unused invite code for this template.
  /// Leaves a team as a member: removes my member document and my discovery
  /// index entry from the cloud, then deletes the local copy.
  Future<void> leaveTeam(String templateId) async {
    final uid = _requireUid();
    final template = await _templates.getTemplate(templateId);
    if (template == null || !template.isShared) {
      throw const TeamServiceException('This is not a team template.');
    }
    if (template.shareRole != 'member') {
      throw const TeamServiceException(
        'The team lead cannot leave this team. Delete the template instead.',
      );
    }

    final templateReference = _firestoreInstance
        .collection('shared_templates')
        .doc(templateId);
    final indexReference = _firestoreInstance
        .collection('users')
        .doc(uid)
        .collection('shared')
        .doc(templateId);
    try {
      final batch = _firestoreInstance.batch()
        ..delete(templateReference.collection('members').doc(uid))
        ..delete(indexReference);
      await batch.commit();
    } on FirebaseException catch (error) {
      throw TeamServiceException(
        error.code == 'permission-denied'
            ? 'Could not leave this team. Connect to the internet and try again.'
            : 'Could not leave this team. ${error.message ?? error.code}',
      );
    }

    final removed = await _templates.removeSharedTemplate(
      uid,
      templateId,
      force: true,
    );
    if (!removed) {
      throw const TeamServiceException(
        'You left the team, but its local copy could not be removed. '
        'Open the app again to finish cleaning up.',
      );
    }
  }

  Future<void> removeMember(String templateId, String memberUid) async {
    final uid = _requireUid();
    if (memberUid == uid) {
      throw const TeamServiceException('The lead cannot remove themselves.');
    }

    final templateReference = _firestoreInstance
        .collection('shared_templates')
        .doc(templateId);
    await templateReference.collection('members').doc(memberUid).delete();

    final invites = await _firestoreInstance
        .collection('invites')
        .where('ownerUid', isEqualTo: uid)
        .get();
    for (final document in invites.docs) {
      final data = document.data();
      if (data['templateId'] != templateId) continue;
      if (data['usedBy'] != null) continue;
      await document.reference.delete();
    }

    final db = await _database.database;
    await db.transaction((txn) async {
      await txn.delete(
        'team_members',
        where: 'owner_uid = ? AND template_id = ? AND member_uid = ?',
        whereArgs: [uid, templateId, memberUid],
      );
      await txn.delete(
        'team_invites',
        where: 'owner_uid = ? AND template_id = ?',
        whereArgs: [uid, templateId],
      );
    });
  }

  Future<List<TeamInvite>> listInvites(String templateId) async {
    final uid = _requireUid();
    final db = await _database.database;
    final rows = await db.query(
      'team_invites',
      where: 'owner_uid = ? AND template_id = ?',
      whereArgs: [uid, templateId],
      orderBy: 'created_at DESC',
    );
    return [
      for (final row in rows)
        TeamInvite(
          ownerUid: row['owner_uid'] as String,
          templateId: row['template_id'] as String,
          code: row['code'] as String,
          createdAt:
              DateTime.tryParse(row['created_at'] as String) ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
          expiresAt: DateTime.tryParse(row['expires_at'] as String? ?? ''),
        ),
    ];
  }

  Future<void> revokeInvite(String templateId, String code) async {
    final uid = _requireUid();
    await _firestoreInstance.collection('invites').doc(code).delete();
    final db = await _database.database;
    await db.delete(
      'team_invites',
      where: 'owner_uid = ? AND template_id = ? AND code = ?',
      whereArgs: [uid, templateId, code],
    );
  }

  Future<void> _upsertLocalMember({
    required String templateId,
    required String memberUid,
    required String displayName,
    required String role,
  }) async {
    final uid = _requireUid();
    final db = await _database.database;
    await db.insert('team_members', {
      'owner_uid': uid,
      'template_id': templateId,
      'member_uid': memberUid,
      'display_name': displayName,
      'role': role,
      'updated_at': _clock().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  String _randomCode() {
    final buffer = StringBuffer();
    for (var index = 0; index < inviteLength; index++) {
      buffer.write(inviteAlphabet[_random.nextInt(inviteAlphabet.length)]);
    }
    return buffer.toString();
  }

  String _displayName(String uid) {
    final name = _database.ownerDisplayName?.trim();
    return name == null || name.isEmpty ? uid : name;
  }

  String _requireUid() {
    final uid = _database.ownerUid;
    if (uid == null) {
      throw const TeamServiceException('Sign in to manage a team.');
    }
    return uid;
  }

  /// Best effort: once the shared copy is published, remove the old personal
  /// cloud template, its versions and its records so a later restore cannot
  /// bring back a stale personal copy.
  Future<void> _deletePersonalCloudCopy(String uid, String templateId) async {
    try {
      final personalTemplate = _firestoreInstance
          .collection('users')
          .doc(uid)
          .collection('templates')
          .doc(templateId);
      final versions = await personalTemplate.collection('versions').get();
      for (final document in versions.docs) {
        await document.reference.delete();
      }
      await personalTemplate.delete();

      final personalRecords = await _firestoreInstance
          .collection('users')
          .doc(uid)
          .collection('records')
          .where('templateId', isEqualTo: templateId)
          .get();
      for (final document in personalRecords.docs) {
        await document.reference.delete();
      }
    } catch (_) {
      // Sharing already succeeded; a stale personal copy is harmless until the
      // next share attempt replaces or removes it.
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
}
