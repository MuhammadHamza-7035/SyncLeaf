# SyncLeaf team templates: approved plan

Save this file as design/team-plan.md. Build chunks T2 to T6 read it.

## Decisions

1. Invite codes are single-use, one per member. 20 characters from `A-HJ-NP-Z2-9`, expire in 7 days (maximum 30).
2. Removing a member also deletes every unused invite for that template.
3. Only the author edits a record. The lead can delete (tombstone) any record but never changes its answers.
4. Members can see, search, summarise and export all team records. Export shows a warning that it contains other people's data.
5. Display name = Firebase displayName, falling back to the part of the email before "@". No extra input.
6. A removed member's local copy (template and records) is deleted on their next online sync. Permission denied for a team means "removed".
7. Members can leave a team.
8. Known limitation: two accounts on the same phone cannot both hold the same shared template. Test with two phones, or a phone and an emulator.
9. Deleted templates and records stay in Firestore as tombstones. No Cloud Functions.
10. Lost invite codes are not recoverable. The lead creates a new one.

## Firestore layout

```text
shared_templates/{templateId}
  ownerUid, name, currentVersion (int), createdAt, updatedAt (serverTimestamp), deleted (bool, soft delete)
shared_templates/{templateId}/versions/{version}
  version, questions[], createdAt
shared_templates/{templateId}/members/{memberUid}
  role ("lead" | "member"), displayName, joinedAt, inviteCode (members only)
shared_templates/{templateId}/records/{recordId}
  id, templateId, templateVersion, answers (map), authorUid, authorName,
  createdAt, updatedAt (serverTimestamp), deleted (bool tombstone)
invites/{code}
  templateId, ownerUid, createdAt, expiresAt, usedBy (null | uid), usedAt
users/{uid}/shared/{templateId}
  templateId, role, joinedAt        (discovery index; role is only a UI hint)
```

Authority: lead = `ownerUid` on the template. Never trust the role in the index.
Personal data stays in `users/{uid}/templates` and `users/{uid}/records` with the existing ISO-string timestamps.
Shared writes use `FieldValue.serverTimestamp()` because the rules require `request.time`. When pulling, convert Timestamps to ISO-8601 UTC strings.

## Rules (copy exactly into firestore.rules)

```text
rules_version = '2';

service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() { return request.auth != null; }
    function me() { return request.auth.uid; }

    function templatePath(templateId) {
      return /databases/$(database)/documents/shared_templates/$(templateId);
    }
    function templateExists(templateId) { return exists(templatePath(templateId)); }
    function templateData(templateId) { return get(templatePath(templateId)).data; }
    function memberPath(templateId, memberUid) {
      return /databases/$(database)/documents/shared_templates/$(templateId)/members/$(memberUid);
    }
    function memberExists(templateId, memberUid) { return exists(memberPath(templateId, memberUid)); }

    function isOwner(templateId) {
      return signedIn()
        && templateExists(templateId)
        && templateData(templateId).get('ownerUid', '') == me();
    }
    function isMember(templateId) {
      return signedIn() && (isOwner(templateId) || memberExists(templateId, me()));
    }

    function invitePath(code) { return /databases/$(database)/documents/invites/$(code); }
    function inviteExists(code) { return exists(invitePath(code)); }
    function inviteData(code) { return get(invitePath(code)).data; }
    function inviteUsable(code, templateId) {
      return inviteExists(code)
        && inviteData(code).get('templateId', '') == templateId
        && inviteData(code).get('usedBy', null) == null
        && inviteData(code).get('expiresAt', request.time) > request.time;
    }

    function nameOk(name) { return name is string && name.size() > 0 && name.size() <= 80; }

    function validTemplateCreate() {
      return signedIn()
        && request.resource.data.get('ownerUid', '') == me()
        && nameOk(request.resource.data.get('name', ''))
        && request.resource.data.get('currentVersion', 0) is int
        && request.resource.data.get('currentVersion', 0) >= 1
        && request.resource.data.get('deleted', false) == false
        && request.resource.data.get('updatedAt', request.time) == request.time;
    }

    // Personal data: unchanged behaviour.
    match /users/{userId}/templates/{templateId} {
      allow read, write: if signedIn() && me() == userId;
      match /versions/{versionId} {
        allow read, write: if signedIn() && me() == userId;
      }
    }
    match /users/{userId}/records/{recordId} {
      allow read, write: if signedIn() && me() == userId;
    }

    // Each user's own team-discovery index.
    match /users/{userId}/shared/{templateId} {
      allow read: if signedIn() && me() == userId;
      allow create: if signedIn() && me() == userId
        && request.resource.data.get('templateId', '') == templateId
        && request.resource.data.get('role', '') in ['lead', 'member'];
      allow delete: if signedIn() && me() == userId;
      allow update: if false;
    }

    match /shared_templates/{templateId} {
      allow get: if isMember(templateId);
      allow create: if validTemplateCreate();
      allow update: if isOwner(templateId)
        && request.resource.data.get('ownerUid', '') == resource.data.get('ownerUid', '')
        && nameOk(request.resource.data.get('name', ''))
        && request.resource.data.get('currentVersion', 0) is int
        && request.resource.data.get('currentVersion', 0) >= resource.data.get('currentVersion', 0)
        && request.resource.data.get('updatedAt', request.time) == request.time;
      allow delete: if false;   // soft delete so members can learn about it
    }

    match /shared_templates/{templateId}/versions/{versionId} {
      allow get, list: if isMember(templateId);
      allow create, update: if isOwner(templateId);
      allow delete: if false;
    }

    // Only the lead can see the member list.
    match /shared_templates/{templateId}/members/{memberUid} {
      allow get, list: if isOwner(templateId);

      allow create: if signedIn() && memberUid == me() && (
        (request.resource.data.get('role', '') == 'lead' && isOwner(templateId))
        ||
        (request.resource.data.get('role', '') == 'member'
          && request.resource.data.get('displayName', '') is string
          && request.resource.data.get('displayName', '').size() <= 60
          && inviteUsable(request.resource.data.get('inviteCode', ''), templateId)
          // The same batch must consume the code (single use).
          && getAfter(invitePath(request.resource.data.get('inviteCode', ''))).data.get('usedBy', null) == me())
      );

      // Lead removes members; a member may leave; the lead cannot remove themselves.
      allow delete: if signedIn() && (
        (isOwner(templateId) && memberUid != me())
        ||
        (memberUid == me() && resource.data.get('role', '') == 'member')
      );
      allow update: if false;   // no self-promotion
    }

    match /shared_templates/{templateId}/records/{recordId} {
      allow get, list: if isMember(templateId);

      allow create: if isMember(templateId)
        && request.resource.data.get('id', '') == recordId
        && request.resource.data.get('templateId', '') == templateId
        && request.resource.data.get('authorUid', '') == me()
        && request.resource.data.get('authorName', '') is string
        && request.resource.data.get('authorName', '').size() <= 60
        && request.resource.data.get('templateVersion', 0) is int
        && request.resource.data.get('answers', {}) is map
        && request.resource.data.get('deleted', false) == false
        && request.resource.data.get('updatedAt', request.time) == request.time;

      allow update: if isMember(templateId)
        && request.resource.data.get('authorUid', '') == resource.data.get('authorUid', '')
        && request.resource.data.get('authorName', '') == resource.data.get('authorName', '')
        && request.resource.data.get('templateId', '') == resource.data.get('templateId', '')
        && request.resource.data.get('updatedAt', request.time) == request.time
        && (
          // A member may edit or soft-delete their own live record.
          (resource.data.get('authorUid', '') == me()
            && resource.data.get('deleted', false) == false)
          ||
          // The lead may delete anyone's record, but not change its answers.
          (isOwner(templateId)
            && request.resource.data.get('deleted', false) == true
            && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['deleted', 'updatedAt']))
        );

      allow delete: if false;   // tombstones only
    }

    match /invites/{code} {
      // A signed-in holder of an unused, unexpired code may read it.
      allow get: if signedIn()
        && inviteExists(code)
        && code.size() == 20
        && inviteData(code).get('usedBy', null) == null
        && inviteData(code).get('expiresAt', request.time) > request.time;

      // Lead listing; the client must query where('ownerUid', '==', uid).
      allow list: if signedIn() && resource.data.get('ownerUid', '') == me();

      allow create: if signedIn()
        && code.matches('^[A-HJ-NP-Z2-9]{20}$')
        && request.resource.data.get('ownerUid', '') == me()
        && request.resource.data.get('templateId', '') != ''
        && isOwner(request.resource.data.get('templateId', ''))
        && request.resource.data.get('usedBy', null) == null
        && request.resource.data.get('expiresAt', request.time) > request.time
        && request.resource.data.get('expiresAt', request.time) < request.time + duration.value(30, 'd')
        && request.resource.data.get('createdAt', request.time) == request.time;

      // Redemption: only together with creating my member document in the same batch.
      allow update: if signedIn()
        && resource.data.get('usedBy', null) == null
        && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['usedBy', 'usedAt'])
        && request.resource.data.get('usedBy', null) == me()
        && existsAfter(memberPath(resource.data.get('templateId', ''), me()));

      allow delete: if signedIn() && resource.data.get('ownerUid', '') == me();
    }

    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

Changes from the Plan agent's draft: the member `create` rule now requires the invite to be consumed in the same batch (`getAfter`), and the invite `update` rule requires my member document to be created in the same batch (`existsAfter`). Without these, a code could be reused or burned without joining.

## Local schema (version 3, approved)

```sql
ALTER TABLE templates ADD COLUMN is_shared INTEGER NOT NULL DEFAULT 0;
ALTER TABLE templates ADD COLUMN share_role TEXT;          -- lead | member
ALTER TABLE templates ADD COLUMN shared_owner_uid TEXT;
ALTER TABLE records ADD COLUMN author_uid TEXT;
ALTER TABLE records ADD COLUMN author_name TEXT;
ALTER TABLE records ADD COLUMN is_shared INTEGER NOT NULL DEFAULT 0;
UPDATE records SET author_uid = owner_uid WHERE author_uid IS NULL;

CREATE TABLE IF NOT EXISTS team_members (
  owner_uid TEXT NOT NULL, template_id TEXT NOT NULL, member_uid TEXT NOT NULL,
  display_name TEXT, role TEXT NOT NULL, updated_at TEXT NOT NULL,
  PRIMARY KEY (owner_uid, template_id, member_uid),
  FOREIGN KEY (template_id) REFERENCES templates(id) ON DELETE CASCADE);

CREATE TABLE IF NOT EXISTS team_invites (
  owner_uid TEXT NOT NULL, template_id TEXT NOT NULL, code TEXT NOT NULL,
  expires_at TEXT, created_at TEXT NOT NULL,
  PRIMARY KEY (owner_uid, code),
  FOREIGN KEY (template_id) REFERENCES templates(id) ON DELETE CASCADE);
```

Existing templates stay personal. Existing records are authored by the local account (a NULL author counts as the active user). Migration deletes nothing.

## Permissions (enforce in repositories, not only in the UI)

- canEditTemplate = not shared, or share_role == lead
- canEditRecord = not shared, or author_uid == active uid
- canDeleteRecord = not shared, or author_uid == active uid, or share_role == lead
- rename, delete and save of a template use canEditTemplate.

## Lead side

Sharing an existing template: publish the template document, every version, the lead's member document and the index entry; then mark the local rows shared (role lead) and queue its records. Best effort: delete the old personal cloud copy so a later restore cannot bring back a stale one.
Removing a member: delete their member document and every unused invite for that template.

## Join

Read `invites/{code}`. One batch: create my member document (role member, displayName, inviteCode), update the invite (usedBy = me, usedAt), create `users/{me}/shared/{templateId}`. Errors to show: invalid, already used, expired, already a member.

## Sync routing

| Local row | Destination |
| --- | --- |
| personal template or record | unchanged, under users/{uid}/ |
| shared template, lead | shared_templates/{id} and versions |
| shared template, member | never uploaded (read-only copy) |
| shared record | shared_templates/{templateId}/records/{id} |

- Shared deletes are soft (`deleted: true`), never `reference.delete()`.
- markAllPending and getSyncItems: only records authored by the active user, plus, for a lead, records of templates where share_role is lead. Member template rows are never uploaded.
- Order: upload first, then pull.

## Pull (download)

1. Read `users/{uid}/shared`.
2. For each entry read the template (role = lead if ownerUid == uid), missing versions, and all records. The lead also reads members.
3. Upsert as synced with is_shared = 1, owner_uid = active uid, author fields from the cloud. Never overwrite a local pending or failed row. Keep older local versions.
4. Cloud-deleted records become locally deleted (only if the local row is synced). A cloud-deleted template is removed locally.
5. Permission denied for one team = removed: delete the local copy and the index entry, continue. A network failure fails the whole pull and keeps uploads blocked.
6. Run the pull behind the existing restore_complete gate: after join, in Restore from cloud, after each upload sync, and when connectivity returns.

## Known limitations (document in README)

- Two accounts on one phone cannot share the same shared template.
- Removing a member cannot erase data already on their phone or exported.
- Tombstones and old versions stay in Firestore.
- The lead is the only administrator. There is no co-lead.
- Members see and can export all team records.
