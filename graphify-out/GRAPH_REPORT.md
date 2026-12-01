# Graph Report - syncleaf  (2026-12-01)

## Corpus Check
- 91 files · ~34,032 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 61 file(s) not represented in the graph (top: .xml 11, .xcconfig 8, (none) 7)
- WARNING: 61 of 211 files seen (29%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 1171 nodes · 1636 edges · 81 communities (63 shown, 18 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 17 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `540efc11`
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
- String?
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
- app_lock_service.dart
- sync_status_screen.dart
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
- sign_in_screen.dart
- firebase_options.dart
- .MessageHandler
- bootstrap.dart
- database_key_service.dart
- templates_screen.dart
- .MessageHandler
- StatelessWidget
- Point
- State
- ../models/form_question.dart
- foundation_placeholder.dart
- main_shell.dart
- Size
- package:flutter/material.dart
- stat_box.dart
- analysis_options.yaml
- splash_screen.dart
- FlutterWindow::OnCreate
- DatabaseMigrationException
- ../models/form_record.dart
- MainActivity.kt
- syncleaf
- LaunchImage.imageset/README.md
- leaf_icon.dart
- register_screen.dart
- export_service_test.dart
- register_validator.dart
- app_buttons.dart
- widget_test.dart
- record_repository_test.dart
- form_record.dart
- package:flutter/material.dart
- summary_service_test.dart
- app_card.dart
- ../theme/app_colors.dart
- SyncService
- package:flutter_test/flutter_test.dart
- TemplateRepository

## God Nodes (most connected - your core abstractions)
1. `Win32Window` - 27 edges
2. `TemplateProvider` - 23 edges
3. `dependencies` - 18 edges
4. `AuthProvider` - 17 edges
5. `RecordProvider` - 15 edges
6. `FlutterWindow` - 12 edges
7. `SyncLeaf: project rules` - 11 edges
8. `SyncProvider` - 9 edges
9. `WindowClassRegistrar` - 8 edges
10. `RecordRepository` - 8 edges

## Surprising Connections (you probably didn't know these)
- `_LayoutTemplateRepository` --inherits--> `TemplateRepository`  [EXTRACTED]
  test/widget_test.dart → lib/data/repositories/template_repository.dart
- `wWinMain()` --calls--> `CreateAndAttachConsole()`  [INFERRED]
  windows/runner/main.cpp → windows/runner/utils.cpp
- `_CountingSyncService` --inherits--> `SyncService`  [EXTRACTED]
  test/sync_provider_test.dart → lib/services/sync_service.dart
- `_GatedSyncService` --inherits--> `SyncService`  [EXTRACTED]
  test/sync_provider_test.dart → lib/services/sync_service.dart
- `_loadTemplateName` --references--> `TemplateProvider`  [EXTRACTED]
  lib/screens/record_detail_screen.dart → lib/providers/template_provider.dart

## Import Cycles
- None detected.

## Communities (81 total, 18 thin omitted)

### Community 0 - "GeneratedPluginRegistrant.swift"
Cohesion: 0.05
Nodes (22): cloud_firestore, Cocoa, connectivity_plus, firebase_auth, firebase_core, Flutter, flutter_secure_storage_darwin, FlutterMacOS (+14 more)

### Community 1 - "form_builder_screen.dart"
Cohesion: 0.07
Nodes (30): addOption, _addQuestion, build, createState, _deleteQuestion, dispose, FormBuilderScreen, _FormBuilderScreenState (+22 more)

### Community 2 - "sync_provider.dart"
Cohesion: 0.05
Nodes (36): _configureOwner, _connectivity, _connectivityChanges, _connectivitySubscription, countFor, _counts, dispose, _error (+28 more)

### Community 3 - "auth_provider.dart"
Cohesion: 0.05
Nodes (29): _applyUser, _authErrorMessage, _authService, clearError, _database, _displayName, _displayNameUid, dispose (+21 more)

### Community 4 - "dependencies"
Cohesion: 0.04
Nodes (44): dependencies, cloud_firestore, connectivity_plus, cupertino_icons, excel, firebase_auth, firebase_core, flutter (+36 more)

### Community 5 - "my_application.cc"
Cohesion: 0.08
Nodes (14): fl_register_plugins(), main(), first_frame_cb(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line() (+6 more)

### Community 6 - "record_provider.dart"
Cohesion: 0.07
Nodes (28): createRecord, deleteRecord, detailError, _detailErrors, _details, detailsFor, _error, isLoadingDetail (+20 more)

### Community 7 - "new_record_screen.dart"
Cohesion: 0.06
Nodes (29): _answers, build, _buildQuestion, _controllers, createState, _dateFor, dispose, _disposeControllers (+21 more)

### Community 8 - "record_repository.dart"
Cohesion: 0.06
Nodes (28): clearDraft, createRecord, _database, deleted, deleteRecord, getCurrentTemplateVersion, getDraft, getQuestions (+20 more)

### Community 9 - "template_repository.dart"
Cohesion: 0.06
Nodes (31): createTemplate, currentVersion, _database, deleted, deleteTemplate, duplicateTemplate, getAllQuestions, getQuestions (+23 more)

### Community 10 - "String?"
Cohesion: 0.11
Nodes (4): wWinMain(), CreateAndAttachConsole(), GetCommandLineArguments(), Utf8FromUtf16()

### Community 11 - "FlutterWindow"
Cohesion: 0.20
Nodes (5): FlutterWindow::OnDestroy(), FlutterWindow, flutter_controller_, project_, Win32Window::OnDestroy()

### Community 12 - "export_summary_screen.dart"
Cohesion: 0.10
Nodes (19): build, createState, _data, _error, _export, _exporting, _exportService, ExportSummaryScreen (+11 more)

### Community 13 - "sync_provider_test.dart"
Cohesion: 0.12
Nodes (9): _activeUploads, firstUploadStarted, followUpUploadFinished, main, maxConcurrentUploads, _records, releaseFirstUpload, uploadCalls (+1 more)

### Community 14 - "record_detail_screen.dart"
Cohesion: 0.11
Nodes (20): RecordProvider, _initialize, _save, _scheduleDraftSave, build, _confirmDelete, createState, _deleting (+12 more)

### Community 15 - "export_service.dart"
Cohesion: 0.10
Nodes (16): _cellValue, _createWorkbook, exportAndShare, ExportData, ExportFileShare, load, _questionColumns, questionsByVersion (+8 more)

### Community 16 - "summary_service.dart"
Cohesion: 0.11
Nodes (18): average, calculate, CheckboxOptionSummary, checkboxQuestions, CheckboxQuestionSummary, count, label, maximum (+10 more)

### Community 17 - "template_provider.dart"
Cohesion: 0.09
Nodes (18): createTemplate, deleteTemplate, duplicateTemplate, _error, _generation, getTemplate, _isCurrent, isEmpty (+10 more)

### Community 18 - "app_colors.dart"
Cohesion: 0.12
Nodes (16): AppColors, error, errorBg, ink, lime, line, muted, screen (+8 more)

### Community 19 - "app_database.dart"
Cohesion: 0.05
Nodes (39): activateUser, _canOpenSecureDatabase, clearActiveUser, close, _configure, _copyLegacyToSecure, _createEmptySecureDatabase, _createSchema (+31 more)

### Community 20 - "sync_service.dart"
Cohesion: 0.11
Nodes (13): attempted, deferred, failed, _firestore, _firestoreInstance, _questionToMap, queueAllLocalData, _records (+5 more)

### Community 21 - "app_lock_service.dart"
Cohesion: 0.11
Nodes (15): AppLockResult, AppLockStatus, authenticate, cancelled, _enabledKey, error, isDeviceSupported, isEnabled (+7 more)

### Community 22 - "sync_status_screen.dart"
Cohesion: 0.16
Nodes (11): SyncProvider, build, build, color, createState, initState, label, _SyncStat (+3 more)

### Community 23 - "app_lock_gate.dart"
Cohesion: 0.11
Nodes (16): appLockService, _authAvailable, _authenticate, _authenticating, build, child, _continueWithoutLock, createState (+8 more)

### Community 24 - "win32_window.cpp"
Cohesion: 0.25
Nodes (3): WindowClassRegistrar, class_registered_, instance_

### Community 25 - "win32_window.cpp"
Cohesion: 0.27
Nodes (3): EnableNonClientDpiScaling, Scale(), Win32Window::Win32Window()

### Community 27 - "records_screen.dart"
Cohesion: 0.15
Nodes (13): build, createState, _formatDate, hasQuery, _matchesQuery, _query, RecordsScreen, _RecordsScreenState (+5 more)

### Community 28 - "Win32Window"
Cohesion: 0.14
Nodes (7): Win32Window::Destroy(), Win32Window::GetClientArea(), Win32Window::Show(), Win32Window, child_content_, quit_on_close_, window_handle_

### Community 29 - "SyncLeaf: project rules"
Cohesion: 0.17
Nodes (11): Code rules, Design fixes (override the HTML), File map (fixed names), Mock data (Phase A), Models, Phases, Product, Routes (declare "new" before ":id" routes) (+3 more)

### Community 30 - "preview_screen.dart"
Cohesion: 0.15
Nodes (11): build, createState, _error, initState, _loading, _numberHint, PreviewScreen, _PreviewScreenState (+3 more)

### Community 31 - "app.dart"
Cohesion: 0.14
Nodes (7): appLockService, authProvider, build, createState, dispose, _router, AppLockService

### Community 32 - "settings_screen.dart"
Cohesion: 0.12
Nodes (15): _appLock, _appLockLoaded, _appLockSaving, _appLockService, createState, initState, _loadAppLock, onChanged (+7 more)

### Community 33 - "form_template.dart"
Cohesion: 0.18
Nodes (7): FormTemplate, id, name, questionCount, questions, recordCount, version

### Community 34 - "form_question.dart"
Cohesion: 0.18
Nodes (9): FormQuestion, id, label, max, min, options, QuestionType, required (+1 more)

### Community 35 - "manifest.json"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 36 - "sign_in_screen.dart"
Cohesion: 0.15
Nodes (13): AuthProvider, build, initState, _signOut, build, createState, dispose, _emailController (+5 more)

### Community 37 - "firebase_options.dart"
Cohesion: 0.20
Nodes (6): android, DefaultFirebaseOptions, ios, macos, web, windows

### Community 39 - "bootstrap.dart"
Cohesion: 0.09
Nodes (18): _appLockService, _authProvider, _authReady, build, createState, dispose, _error, _firebaseReady (+10 more)

### Community 41 - "database_key_service.dart"
Cohesion: 0.17
Nodes (6): DatabaseKeyService, _generateKey, getOrCreateKey, _keyLength, _keyName, _storage

### Community 42 - "templates_screen.dart"
Cohesion: 0.11
Nodes (20): TemplateProvider, _loadTemplate, _save, _loadTemplate, _loadTemplate, build, _controller, createState (+12 more)

### Community 44 - "StatelessWidget"
Cohesion: 0.18
Nodes (10): _AgeStat, _SummaryBar, _QuestionEditor, _PreviewQuestion, _EmptyRecordsState, _AlwaysOnRow, _GroupTitle, _SwitchRow (+2 more)

### Community 45 - "Point"
Cohesion: 0.50
Nodes (3): Point, x, y

### Community 46 - "State"
Cohesion: 0.27
Nodes (8): SyncLeafApp, _SyncLeafAppState, NewRecordScreen, _NewRecordScreenState, _RenameTemplateDialog, _RenameTemplateDialogState, AppLockGate, _AppLockGateState

### Community 47 - "../models/form_question.dart"
Cohesion: 0.25
Nodes (5): mockRecords, mockSummary, mockSyncCounts, mockTemplates, patientIntakeQuestions

### Community 48 - "foundation_placeholder.dart"
Cohesion: 0.25
Nodes (5): build, description, detail, FoundationPlaceholder, title

### Community 49 - "main_shell.dart"
Cohesion: 0.25
Nodes (5): build, currentLocation, MainShell, navigationShell, _selectDestination

### Community 50 - "Size"
Cohesion: 0.50
Nodes (3): Size, height, width

### Community 51 - "package:flutter/material.dart"
Cohesion: 0.33
Nodes (5): build, ScreenHeader, subtitle, title, trailing

### Community 52 - "stat_box.dart"
Cohesion: 0.29
Nodes (5): build, icon, label, StatBox, value

### Community 53 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 54 - "splash_screen.dart"
Cohesion: 0.13
Nodes (10): _BrandMark, build, error, _gradientEnd, _gradientMiddle, _gradientStart, _lime, onRetry (+2 more)

### Community 55 - "FlutterWindow::OnCreate"
Cohesion: 0.40
Nodes (3): RegisterPlugins(), FlutterWindow::OnCreate(), Win32Window::OnCreate()

### Community 57 - "../models/form_record.dart"
Cohesion: 0.33
Nodes (4): SyncStatus, build, status, StatusTag

### Community 66 - "leaf_icon.dart"
Cohesion: 0.14
Nodes (10): build, color, LeafIcon, _LeafPainter, _leafPath, paint, shouldRepaint, size (+2 more)

### Community 67 - "register_screen.dart"
Cohesion: 0.11
Nodes (13): _confirmController, _confirmVisible, createState, dispose, _emailController, _formKey, _goToSignIn, _nameController (+5 more)

### Community 69 - "register_validator.dart"
Cohesion: 0.20
Nodes (7): confirmPassword, email, _emailPattern, fullName, minimumPasswordLength, password, RegisterValidator

### Community 70 - "app_buttons.dart"
Cohesion: 0.20
Nodes (8): AppLimeButton, AppPrimaryButton, AppSecondaryButton, build, busy, icon, label, onPressed

### Community 72 - "record_repository_test.dart"
Cohesion: 0.15
Nodes (12): AppDatabase, RecordRepository, database, directory, main, repository, database, directory (+4 more)

### Community 73 - "form_record.dart"
Cohesion: 0.22
Nodes (6): answers, createdAt, FormRecord, id, templateId, templateVersion

### Community 75 - "summary_service_test.dart"
Cohesion: 0.25
Nodes (4): main, service, versionOneQuestions, versionTwoQuestions

### Community 76 - "app_card.dart"
Cohesion: 0.29
Nodes (4): AppCard, build, child, padding

### Community 77 - "../theme/app_colors.dart"
Cohesion: 0.40
Nodes (3): BrandLogo, build, compact

### Community 78 - "SyncService"
Cohesion: 0.67
Nodes (3): SyncService, _CountingSyncService, _GatedSyncService

## Knowledge Gaps
- **601 isolated node(s):** `_minimumSplashDuration`, `_splashClock`, `_authProvider`, `_appLockService`, `_firebaseReady` (+596 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 819 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **18 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Win32Window` connect `Win32Window` to `.MessageHandler`, `String?`, `FlutterWindow`, `Point`, `Size`, `FlutterWindow::OnCreate`, `win32_window.cpp`?**
  _High betweenness centrality (0.065) - this node is a cross-community bridge._
- **What connects `_minimumSplashDuration`, `_splashClock`, `_authProvider` to the rest of the system?**
  _601 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `GeneratedPluginRegistrant.swift` be split into smaller, more focused modules?**
  _Cohesion score 0.04964539007092199 - nodes in this community are weakly interconnected._
- **Why does `TemplateProvider` connect `templates_screen.dart` to `form_builder_screen.dart`, `new_record_screen.dart`, `record_detail_screen.dart`, `State`, `template_provider.dart`, `sync_status_screen.dart`, `records_screen.dart`, `preview_screen.dart`?**
  _High betweenness centrality (0.019) - this node is a cross-community bridge._
- **Should `form_builder_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.06666666666666667 - nodes in this community are weakly interconnected._
- **Why does `FlutterWindow` connect `FlutterWindow` to `String?`, `.MessageHandler`, `Win32Window`, `FlutterWindow::OnCreate`?**
  _High betweenness centrality (0.018) - this node is a cross-community bridge._
- **Should `sync_provider.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.05128205128205128 - nodes in this community are weakly interconnected._