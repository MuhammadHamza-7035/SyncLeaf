# SyncLeaf

An offline-first form builder and field data collection app, built with Flutter for healthcare workers and field researchers who work with unreliable internet. Developed as a university Flutter semester project.

## Features

- **Form builder:** create reusable templates with short text, long text, number, date and checkbox questions; reorder, duplicate and preview them.
- **Template versioning:** changing the questions of a template that has records creates a new version, so older records keep their original structure.
- **Offline data entry:** input validation and automatic draft saving.
- **Record management:** search, view, edit and delete records.
- **Summary and export:** totals, checkbox percentages and number statistics, exported to Excel (`.xlsx`).
- **Cloud sync:** uploads to Cloud Firestore with pending, synced and failed statuses, automatic retry and a manual **Retry now** button.
- **Restore from cloud:** downloads your templates and records on a new or reinstalled device, while keeping local unsynced changes.
- **Team templates:** a lead shares a template with a team using single-use invite codes. Members collect records into the same form, see who wrote each record, and can leave the team; only the author edits a record, and only the author or the lead deletes one.
- **Security:** email/password sign-in and account registration, encrypted local database and optional app lock (biometrics or device PIN).

## Tech stack

| Area | Packages |
| --- | --- |
| Framework | Flutter (Dart) |
| State management | `provider` |
| Navigation | `go_router` |
| Local database | `sqflite_sqlcipher`, `flutter_secure_storage` |
| Cloud | `firebase_core`, `firebase_auth`, `cloud_firestore` |
| Connectivity and settings | `connectivity_plus`, `shared_preferences` |
| App lock | `local_auth` |
| Export | `excel`, `share_plus`, `path_provider` |
| Testing | `flutter_test`, `sqflite_common_ffi` |
| Font | Inter (bundled) |

## Getting started

### Requirements

- Flutter SDK
- An Android device or emulator
- A Firebase project
- [Firebase CLI](https://firebase.google.com/docs/cli) and FlutterFire CLI

### 1. Clone and install

```bash
git clone https://github.com/<your-username>/syncleaf.git
cd syncleaf
flutter pub get
```

### 2. Connect Firebase

```bash
firebase login
dart pub global activate flutterfire_cli
flutterfire configure
```

Then, in the Firebase console:

1. Enable **Email/Password** under Authentication.
2. Optionally add a user under **Authentication > Users**, or create one in the app from the **Create account** link on the sign-in screen.
3. Create a **Firestore Database**.

Publish the security rules, which limit each user to their own data:

```bash
firebase deploy --project <your-project-id> --only firestore:rules
```

### 3. Run

```bash
flutter run
```

Creating an account and the first sign-in need an internet connection. After that, the app works offline.

## Testing and building

```bash
flutter analyze
flutter test
flutter build apk --release
```

## Project structure

```text
lib/
  data/
    local/          Encrypted database and migration
    repositories/   Template and record storage
  models/           Data models
  providers/        App state
  router/           Routes
  screens/          App screens
  services/         Authentication, sync, export and app lock
  theme/            Colors and theme
  widgets/          Shared UI components
assets/fonts/       Inter font files
test/               Automated tests
firestore.rules     Cloud access rules
```

## How sync works

The local database is the source of truth. New and changed data is marked **pending** and uploaded when the device is online and automatic retry is enabled. Successful uploads become **synced**; unsuccessful ones become **failed** and can be retried.

Data can be downloaded to a new or reinstalled device with **Restore from cloud** on the Settings screen. The first restore runs before anything is uploaded for a signed-in account, so the seeded local template cannot overwrite your real cloud data. Restored rows are marked synced, and local-only or unsynced rows are never replaced.

## Team templates

A personal template becomes a team template when its lead shares it. The lead publishes the template, every version, the member list and an invite code; members join with a single-use 20-character code that expires after seven days. Authority is always the template's `ownerUid`, never a cached role.

When the lead shares a template, the existing personal cloud copy is removed so a later restore cannot bring back a stale version. Member copies are read-only: they are downloaded from the team and never uploaded. Shared deletes are soft (a `deleted` tombstone), so every member's next pull removes the template locally. A member who leaves deletes their member document, their discovery index entry and their local copy. Removing a member also deletes every unused invite for that template.

| Action | Personal | Team lead | Team member |
| --- | --- | --- | --- |
| Rename, delete or save the template | Yes | Yes | No |
| Create, search, summarise and export records | Yes | Yes | Yes |
| Edit a record | Yes | Author only | Author only |
| Delete a record | Yes | Any author | Author only |
| Manage invites and members | No | Yes | No |
| Leave the team | No | No (delete instead) | Yes |

The records list and detail screen show the author for shared records. Exports of shared templates include an **Author** column and a warning that the file contains other people's data.

## Limitations

- Sync does not run in the background while the app is closed.
- Exported Excel files are **not encrypted**.
- Drafts are device-local, so a device swap loses in-progress forms.
- Personal cloud deletes are not tombstoned: restore cannot apply remote personal deletions, and a stale device can resurrect deleted personal data.
- An older app restores an unknown question type as short text.
- Two accounts on the same phone cannot both hold the same shared template. Test with two phones, or a phone and an emulator.
- Removing a member cannot erase data already on their phone or exported from it.
- Team tombstones and old template versions stay in Firestore.
- The lead is the only administrator. There is no co-lead.
- Members can see and export all team records, not just their own.
- Lost invite codes are not recoverable. The lead creates a new one.
- Developed for Android; other platforms are not verified.
- This is an academic project and has not been audited for use with real patient data.
