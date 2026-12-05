# Graph Report - syncleaf  (2026-12-05)

## Corpus Check
- 108 files · ~57,617 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 61 file(s) not represented in the graph (top: .xml 11, .xcconfig 8, (none) 7)
- WARNING: 61 of 229 files seen (27%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 1670 nodes · 2332 edges · 84 communities (72 shown, 12 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 17 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `d15e5c10`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- GeneratedPluginRegistrant.swift
- form_builder_screen.dart
- sync_provider.dart
- auth_provider.dart
- dependencies
- my_application.cc
- record_provider.dart
- new_record_screen.dart
- record_repository.dart
- template_repository.dart
- AuthProvider
- FlutterWindow
- export_summary_screen.dart
- sync_provider_test.dart
- record_detail_screen.dart
- export_service.dart
- summary_service.dart
- template_provider.dart
- app_colors.dart
- app_database.dart
- sync_service.dart
- template_transfer_service.dart
- ../models/form_template.dart
- app_lock_gate.dart
- win32_window.cpp
- win32_window.cpp
- app_router.dart
- records_screen.dart
- Win32Window
- SyncLeaf: project rules
- preview_screen.dart
- app.dart
- settings_screen.dart
- form_template.dart
- form_question.dart
- manifest.json
- team_pull_test.dart
- firebase_options.dart
- .MessageHandler
- bootstrap.dart
- database_key_service.dart
- templates_screen.dart
- team_screen.dart
- StatelessWidget
- Point
- State
- ../models/form_question.dart
- restore_service.dart
- package:flutter/material.dart
- team_service.dart
- package:flutter/material.dart
- stat_box.dart
- analysis_options.yaml
- splash_screen.dart
- .MessageHandler
- restore_service_test.dart
- MainActivity.kt
- syncleaf
- LaunchImage.imageset/README.md
- leaf_icon.dart
- register_screen.dart
- export_service_test.dart
- register_validator.dart
- sign_in_screen.dart
- team_permissions_test.dart
- record_repository_test.dart
- form_record.dart
- CloudReader
- sync_service_test.dart
- template_transfer_test.dart
- sync_writer.dart
- ../models/form_record.dart
- Exception
- app_buttons.dart
- team_member.dart
- FlutterWindow::OnCreate
- SharedCloudReader
- Size

## God Nodes (most connected - your core abstractions)
1. `TemplateProvider` - 28 edges
2. `Win32Window` - 27 edges
3. `dependencies` - 19 edges
4. `AuthProvider` - 17 edges
5. `RecordProvider` - 15 edges
6. `SyncProvider` - 14 edges
7. `FlutterWindow` - 12 edges
8. `TemplateRepository` - 11 edges
9. `SyncLeaf: project rules` - 11 edges
10. `RecordRepository` - 11 edges

## Surprising Connections (you probably didn't know these)
- `_FakeTemplateRepository` --inherits--> `TemplateRepository`  [EXTRACTED]
  test/team_permissions_test.dart → lib/data/repositories/template_repository.dart
- `_LayoutTemplateRepository` --inherits--> `TemplateRepository`  [EXTRACTED]
  test/widget_test.dart → lib/data/repositories/template_repository.dart
- `_FakeRecordRepository` --inherits--> `RecordRepository`  [EXTRACTED]
  test/team_permissions_test.dart → lib/data/repositories/record_repository.dart
- `wWinMain()` --calls--> `CreateAndAttachConsole()`  [INFERRED]
  windows/runner/main.cpp → windows/runner/utils.cpp
- `_FailingRestoreService` --inherits--> `CloudRestoreService`  [EXTRACTED]
  test/sync_provider_test.dart → lib/services/restore_service.dart

## Import Cycles
- None detected.

## Communities (84 total, 12 thin omitted)

### Community 0 - "GeneratedPluginRegistrant.swift"
Cohesion: 0.05
Nodes (23): cloud_firestore, Cocoa, connectivity_plus, file_picker_darwin, firebase_auth, firebase_core, Flutter, flutter_secure_storage_darwin (+15 more)

### Community 1 - "form_builder_screen.dart"
Cohesion: 0.06
Nodes (29): addOption, _addQuestion, build, createState, _deleteQuestion, dispose, ensureOptionCount, fromQuestion (+21 more)

### Community 2 - "sync_provider.dart"
Cohesion: 0.04
Nodes (52): _attemptRestore, _clearRestoreFlag, _configureOwner, _connectivity, _connectivityChanges, _connectivitySubscription, countFor, _counts (+44 more)

### Community 3 - "auth_provider.dart"
Cohesion: 0.05
Nodes (30): _applyUser, _authErrorMessage, _authorNameFor, _authService, clearError, _database, _displayName, _displayNameUid (+22 more)

### Community 4 - "dependencies"
Cohesion: 0.04
Nodes (45): dependencies, cloud_firestore, connectivity_plus, cupertino_icons, excel, file_picker, firebase_auth, firebase_core (+37 more)

### Community 5 - "my_application.cc"
Cohesion: 0.08
Nodes (14): fl_register_plugins(), main(), first_frame_cb(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line() (+6 more)

### Community 6 - "record_provider.dart"
Cohesion: 0.06
Nodes (31): activeUid, applyRestoreGeneration, createRecord, deleteRecord, detailError, _detailErrors, _details, detailsFor (+23 more)

### Community 7 - "new_record_screen.dart"
Cohesion: 0.06
Nodes (30): _answers, build, _buildQuestion, _controllers, createState, _dateFor, dispose, _disposeControllers (+22 more)

### Community 8 - "record_repository.dart"
Cohesion: 0.05
Nodes (35): clearDraft, CloudRecordRestoreResult, createRecord, _database, deleted, deleteRecord, getCurrentTemplateVersion, getDraft (+27 more)

### Community 9 - "template_repository.dart"
Cohesion: 0.04
Nodes (51): _canEditTemplate, cloudDeleted, CloudTemplateRestoreResult, createTemplate, currentVersion, _database, deleted, _deleteLocalTemplateRows (+43 more)

### Community 10 - "AuthProvider"
Cohesion: 0.20
Nodes (8): AuthProvider, build, initState, _submit, build, _signOut, build, initState

### Community 11 - "FlutterWindow"
Cohesion: 0.20
Nodes (5): FlutterWindow::OnDestroy(), FlutterWindow, flutter_controller_, project_, Win32Window::OnDestroy()

### Community 12 - "export_summary_screen.dart"
Cohesion: 0.09
Nodes (21): build, createState, _data, _error, _export, _exporting, _exportService, ExportSummaryScreen (+13 more)

### Community 13 - "sync_provider_test.dart"
Cohesion: 0.09
Nodes (19): CloudRestoreService, SyncService, _activeUploads, calls, _CountingSyncService, _FailingRestoreService, firstUploadStarted, followUpUploadFinished (+11 more)

### Community 14 - "record_detail_screen.dart"
Cohesion: 0.11
Nodes (19): RecordProvider, _initialize, _save, _scheduleDraftSave, build, _confirmDelete, createState, _deleting (+11 more)

### Community 15 - "export_service.dart"
Cohesion: 0.10
Nodes (16): _authorLabel, _cellValue, _createWorkbook, exportAndShare, ExportFileShare, load, _questionColumns, questionsByVersion (+8 more)

### Community 16 - "summary_service.dart"
Cohesion: 0.10
Nodes (19): average, calculate, checkboxQuestions, CheckboxQuestionSummary, count, label, maximum, minimum (+11 more)

### Community 17 - "template_provider.dart"
Cohesion: 0.08
Nodes (21): applyRestoreGeneration, createTemplate, deleteTemplate, duplicateTemplate, _error, _generation, getTemplate, importTemplate (+13 more)

### Community 18 - "app_colors.dart"
Cohesion: 0.12
Nodes (16): AppColors, error, errorBg, ink, lime, line, muted, screen (+8 more)

### Community 19 - "app_database.dart"
Cohesion: 0.04
Nodes (43): activateUser, _canOpenSecureDatabase, clearActiveUser, close, _configure, _copyLegacyToSecure, _createEmptySecureDatabase, _createSchema (+35 more)

### Community 20 - "sync_service.dart"
Cohesion: 0.05
Nodes (24): attempted, _authorName, deferred, failed, failureMessage, _genericMessage, _permissionMessage, _questionToMap (+16 more)

### Community 21 - "template_transfer_service.dart"
Cohesion: 0.05
Nodes (37): bytes, clear, decode, decodeBytes, encodeTemplate, file, fileNameFor, _filePicker (+29 more)

### Community 22 - "../models/form_template.dart"
Cohesion: 0.29
Nodes (5): canDeleteRecord, canEditRecord, canEditTemplate, roleLabel, TeamPermissions

### Community 23 - "app_lock_gate.dart"
Cohesion: 0.05
Nodes (35): AppLockResult, AppLockService, AppLockStatus, authenticate, cancelled, _enabledKey, error, isDeviceSupported (+27 more)

### Community 24 - "win32_window.cpp"
Cohesion: 0.25
Nodes (3): WindowClassRegistrar, class_registered_, instance_

### Community 25 - "win32_window.cpp"
Cohesion: 0.27
Nodes (3): EnableNonClientDpiScaling, Scale(), Win32Window::Win32Window()

### Community 27 - "records_screen.dart"
Cohesion: 0.13
Nodes (15): build, createState, _EmptyRecordsState, _formatDate, hasQuery, _matchesQuery, _metaLine, _query (+7 more)

### Community 28 - "Win32Window"
Cohesion: 0.14
Nodes (7): Win32Window::Destroy(), Win32Window::GetClientArea(), Win32Window::Show(), Win32Window, child_content_, quit_on_close_, window_handle_

### Community 29 - "SyncLeaf: project rules"
Cohesion: 0.17
Nodes (11): Code rules, Design fixes (override the HTML), File map (fixed names), Mock data (Phase A), Models, Phases, Product, Routes (declare "new" before ":id" routes) (+3 more)

### Community 30 - "preview_screen.dart"
Cohesion: 0.10
Nodes (16): build, description, detail, FoundationPlaceholder, title, build, createState, _error (+8 more)

### Community 31 - "app.dart"
Cohesion: 0.09
Nodes (13): appLockService, authProvider, build, createState, dispose, _router, color, createState (+5 more)

### Community 32 - "settings_screen.dart"
Cohesion: 0.11
Nodes (15): _appLock, _appLockLoaded, _appLockSaving, _appLockService, createState, enabled, initState, _loadAppLock (+7 more)

### Community 33 - "form_template.dart"
Cohesion: 0.15
Nodes (10): FormTemplate, id, isShared, name, questionCount, questions, recordCount, sharedOwnerUid (+2 more)

### Community 34 - "form_question.dart"
Cohesion: 0.17
Nodes (9): FormQuestion, id, label, max, min, options, QuestionType, required (+1 more)

### Community 35 - "manifest.json"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 36 - "team_pull_test.dart"
Cohesion: 0.06
Nodes (30): activateUser, answers, authorName, authorUid, currentVersion, database, deleted, deletedIndexEntries (+22 more)

### Community 37 - "firebase_options.dart"
Cohesion: 0.20
Nodes (6): android, DefaultFirebaseOptions, ios, macos, web, windows

### Community 39 - "bootstrap.dart"
Cohesion: 0.09
Nodes (18): _appLockService, _authProvider, _authReady, build, createState, dispose, _error, _firebaseReady (+10 more)

### Community 41 - "database_key_service.dart"
Cohesion: 0.18
Nodes (6): DatabaseKeyService, _generateKey, getOrCreateKey, _keyLength, _keyName, _storage

### Community 42 - "templates_screen.dart"
Cohesion: 0.05
Nodes (41): SyncProvider, TemplateProvider, _loadTemplate, _save, _loadTemplate, _loadTemplate, _restoreFromCloud, build (+33 more)

### Community 43 - "team_screen.dart"
Cohesion: 0.06
Nodes (36): build, _busyInviteCode, _busyMemberUid, _copyCode, _createInvite, createState, _creatingInvite, _error (+28 more)

### Community 44 - "StatelessWidget"
Cohesion: 0.18
Nodes (10): _AgeStat, _SummaryBar, _QuestionEditor, _ReadOnlyQuestion, _AlwaysOnRow, _GroupTitle, _RestoreRow, _SwitchRow (+2 more)

### Community 45 - "Point"
Cohesion: 0.50
Nodes (3): Point, x, y

### Community 46 - "State"
Cohesion: 0.17
Nodes (14): SyncLeafApp, _SyncLeafAppState, FormBuilderScreen, _FormBuilderScreenState, NewRecordScreen, _NewRecordScreenState, PreviewScreen, _PreviewScreenState (+6 more)

### Community 47 - "../models/form_question.dart"
Cohesion: 0.15
Nodes (9): mockRecords, mockSummary, mockSyncCounts, mockTemplates, patientIntakeQuestions, minimumSingleChoiceOptions, QuestionValidator, singleChoice (+1 more)

### Community 48 - "restore_service.dart"
Cohesion: 0.03
Nodes (68): answers, _asAnswers, _asInt, _asString, authorName, authorUid, CloudRecord, CloudTemplate (+60 more)

### Community 49 - "package:flutter/material.dart"
Cohesion: 0.11
Nodes (10): main, AppTheme, BrandLogo, build, compact, build, currentLocation, MainShell (+2 more)

### Community 50 - "team_service.dart"
Cohesion: 0.06
Nodes (29): createInvite, _database, _deletePersonalCloudCopy, _displayName, _firestore, _firestoreInstance, _hasLocalTeamCopy, inviteAlphabet (+21 more)

### Community 51 - "package:flutter/material.dart"
Cohesion: 0.15
Nodes (9): AppCard, build, child, padding, build, ScreenHeader, subtitle, title (+1 more)

### Community 52 - "stat_box.dart"
Cohesion: 0.29
Nodes (5): build, icon, label, StatBox, value

### Community 53 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 54 - "splash_screen.dart"
Cohesion: 0.12
Nodes (11): _BrandMark, build, error, _gradientEnd, _gradientMiddle, _gradientStart, _lime, onRetry (+3 more)

### Community 57 - "restore_service_test.dart"
Cohesion: 0.11
Nodes (14): activateUser, database, directory, main, readRecords, readTemplates, records, templates (+6 more)

### Community 66 - "leaf_icon.dart"
Cohesion: 0.14
Nodes (10): build, color, LeafIcon, _LeafPainter, _leafPath, paint, shouldRepaint, size (+2 more)

### Community 67 - "register_screen.dart"
Cohesion: 0.12
Nodes (12): _confirmController, _confirmVisible, createState, dispose, _emailController, _formKey, _goToSignIn, _nameController (+4 more)

### Community 68 - "export_service_test.dart"
Cohesion: 0.10
Nodes (12): main, main, choiceQuestion, main, _createVersionTwoSchema, execute, _insertVersionTwoData, main (+4 more)

### Community 69 - "register_validator.dart"
Cohesion: 0.20
Nodes (7): confirmPassword, email, _emailPattern, fullName, minimumPasswordLength, password, RegisterValidator

### Community 70 - "sign_in_screen.dart"
Cohesion: 0.20
Nodes (7): createState, dispose, _emailController, _passwordController, _passwordVisible, SignInScreen, _SignInScreenState

### Community 71 - "team_permissions_test.dart"
Cohesion: 0.06
Nodes (22): RecordDetails, TemplateRepository, main, details, _FakeTemplateRepository, getRecordDetails, getRecords, getTemplate (+14 more)

### Community 72 - "record_repository_test.dart"
Cohesion: 0.14
Nodes (13): AppDatabase, RecordRepository, database, directory, main, repository, _FakeRecordRepository, database (+5 more)

### Community 73 - "form_record.dart"
Cohesion: 0.18
Nodes (9): answers, authorName, authorUid, createdAt, FormRecord, id, isShared, templateId (+1 more)

### Community 74 - "CloudReader"
Cohesion: 0.67
Nodes (3): CloudReader, FirestoreCloudReader, _FakeCloudReader

### Community 75 - "sync_service_test.dart"
Cohesion: 0.05
Nodes (42): activateUser, data, database, db, deleted, deleteDocument, deletes, denyPath (+34 more)

### Community 76 - "template_transfer_test.dart"
Cohesion: 0.14
Nodes (11): TemplateTransferService, database, directory, _document, main, _questionJson, _questions, _rejectedWith (+3 more)

### Community 78 - "sync_writer.dart"
Cohesion: 0.11
Nodes (14): deleteDocument, _encode, _firestore, FirestoreSyncWriter, _instance, listDocumentIds, message, queryDocumentIds (+6 more)

### Community 79 - "../models/form_record.dart"
Cohesion: 0.40
Nodes (4): SyncStatus, build, status, StatusTag

### Community 82 - "Exception"
Cohesion: 0.18
Nodes (9): DatabaseMigrationException, message, PermissionDeniedException, toString, TemplateNameException, SyncDocumentNotFoundException, SyncPermissionDeniedException, TeamServiceException (+1 more)

### Community 83 - "app_buttons.dart"
Cohesion: 0.20
Nodes (8): AppLimeButton, AppPrimaryButton, AppSecondaryButton, build, busy, icon, label, onPressed

### Community 84 - "team_member.dart"
Cohesion: 0.12
Nodes (13): code, createdAt, expiresAt, ownerUid, TeamInvite, templateId, displayName, memberUid (+5 more)

### Community 86 - "FlutterWindow::OnCreate"
Cohesion: 0.40
Nodes (3): RegisterPlugins(), FlutterWindow::OnCreate(), Win32Window::OnCreate()

### Community 87 - "SharedCloudReader"
Cohesion: 0.50
Nodes (5): EmptySharedCloudReader, FirestoreSharedCloudReader, SharedCloudReader, SharedIndexCleaner, _FakeSharedReader

### Community 89 - "Size"
Cohesion: 0.50
Nodes (3): Size, height, width

## Knowledge Gaps
- **1013 isolated node(s):** `TemplateSyncItem`, `CloudTemplateRestoreResult`, `SharedTemplatePullResult`, `message`, `id` (+1008 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1239 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **12 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Win32Window` connect `Win32Window` to `Size`, `.MessageHandler`, `FlutterWindow`, `Point`, `sync_service.dart`, `FlutterWindow::OnCreate`, `win32_window.cpp`?**
  _High betweenness centrality (0.047) - this node is a cross-community bridge._
- **What connects `TemplateSyncItem`, `CloudTemplateRestoreResult`, `SharedTemplatePullResult` to the rest of the system?**
  _1013 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `GeneratedPluginRegistrant.swift` be split into smaller, more focused modules?**
  _Cohesion score 0.04846938775510204 - nodes in this community are weakly interconnected._
- **Why does `RecordRepository` connect `record_repository_test.dart` to `sync_provider.dart`, `record_provider.dart`, `record_repository.dart`, `sync_provider_test.dart`, `export_service.dart`, `restore_service.dart`, `team_service.dart`, `sync_service.dart`?**
  _High betweenness centrality (0.019) - this node is a cross-community bridge._
- **Should `form_builder_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.06451612903225806 - nodes in this community are weakly interconnected._
- **Why does `TemplateRepository` connect `team_permissions_test.dart` to `sync_provider.dart`, `record_repository_test.dart`, `template_repository.dart`, `template_transfer_test.dart`, `export_service.dart`, `restore_service.dart`, `template_provider.dart`, `team_service.dart`, `sync_service.dart`?**
  _High betweenness centrality (0.017) - this node is a cross-community bridge._
- **Should `sync_provider.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.03571428571428571 - nodes in this community are weakly interconnected._