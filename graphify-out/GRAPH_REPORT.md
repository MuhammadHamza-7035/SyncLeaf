# Graph Report - syncleaf  (2026-11-29)

## Corpus Check
- 83 files · ~29,890 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 57 file(s) not represented in the graph (top: .xcconfig 8, (none) 7, .xml 7)
- WARNING: 57 of 186 files seen (31%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 1039 nodes · 1450 edges · 67 communities (53 shown, 14 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 17 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `5efb9676`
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
- sign_in_screen.dart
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
- form_record.dart
- firebase_options.dart
- .MessageHandler
- main.dart
- windows/flutter/generated_plugin_registrant.cc
- database_key_service.dart
- TemplateProvider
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
- SyncService
- flutter_window.cpp
- DatabaseMigrationException
- ../models/form_record.dart
- MainActivity.kt
- syncleaf
- LaunchImage.imageset/README.md
- TemplateRepository

## God Nodes (most connected - your core abstractions)
1. `Win32Window` - 27 edges
2. `TemplateProvider` - 21 edges
3. `dependencies` - 18 edges
4. `RecordProvider` - 15 edges
5. `FlutterWindow` - 12 edges
6. `SyncLeaf: project rules` - 11 edges
7. `AuthProvider` - 10 edges
8. `SyncProvider` - 9 edges
9. `WindowClassRegistrar` - 8 edges
10. `RecordRepository` - 7 edges

## Surprising Connections (you probably didn't know these)
- `_LayoutTemplateRepository` --inherits--> `TemplateRepository`  [EXTRACTED]
  test/widget_test.dart → lib/data/repositories/template_repository.dart
- `FlutterWindow::OnCreate()` --calls--> `RegisterPlugins()`  [INFERRED]
  windows/runner/flutter_window.cpp → windows/flutter/generated_plugin_registrant.cc
- `wWinMain()` --calls--> `CreateAndAttachConsole()`  [INFERRED]
  windows/runner/main.cpp → windows/runner/utils.cpp
- `_CountingSyncService` --inherits--> `SyncService`  [EXTRACTED]
  test/sync_provider_test.dart → lib/services/sync_service.dart
- `_GatedSyncService` --inherits--> `SyncService`  [EXTRACTED]
  test/sync_provider_test.dart → lib/services/sync_service.dart

## Import Cycles
- None detected.

## Communities (67 total, 14 thin omitted)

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
Cohesion: 0.07
Nodes (22): _applyUser, _authErrorMessage, _authService, _database, dispose, email, _error, initialize (+14 more)

### Community 4 - "dependencies"
Cohesion: 0.05
Nodes (37): dependencies, cloud_firestore, connectivity_plus, cupertino_icons, excel, firebase_auth, firebase_core, flutter (+29 more)

### Community 5 - "my_application.cc"
Cohesion: 0.08
Nodes (14): fl_register_plugins(), main(), first_frame_cb(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line() (+6 more)

### Community 6 - "record_provider.dart"
Cohesion: 0.07
Nodes (28): createRecord, deleteRecord, detailError, _detailErrors, _details, detailsFor, _error, isLoadingDetail (+20 more)

### Community 7 - "new_record_screen.dart"
Cohesion: 0.06
Nodes (30): _answers, build, _buildQuestion, _controllers, createState, _dateFor, dispose, _disposeControllers (+22 more)

### Community 8 - "record_repository.dart"
Cohesion: 0.07
Nodes (28): clearDraft, createRecord, _database, deleted, deleteRecord, getCurrentTemplateVersion, getDraft, getQuestions (+20 more)

### Community 9 - "template_repository.dart"
Cohesion: 0.07
Nodes (26): createTemplate, currentVersion, _database, deleted, duplicateTemplate, getAllQuestions, getQuestions, getSyncItems (+18 more)

### Community 10 - "String?"
Cohesion: 0.05
Nodes (19): AppLockResult, AppLockStatus, authenticate, cancelled, _enabledKey, error, isDeviceSupported, isEnabled (+11 more)

### Community 11 - "FlutterWindow"
Cohesion: 0.20
Nodes (5): FlutterWindow::OnDestroy(), FlutterWindow, flutter_controller_, project_, Win32Window::OnDestroy()

### Community 12 - "export_summary_screen.dart"
Cohesion: 0.10
Nodes (17): build, createState, _data, _error, _export, _exporting, _exportService, initState (+9 more)

### Community 13 - "sync_provider_test.dart"
Cohesion: 0.05
Nodes (23): AppDatabase, RecordRepository, main, database, directory, main, repository, main (+15 more)

### Community 14 - "record_detail_screen.dart"
Cohesion: 0.11
Nodes (19): RecordProvider, _initialize, _save, _scheduleDraftSave, build, _confirmDelete, createState, _deleting (+11 more)

### Community 15 - "export_service.dart"
Cohesion: 0.11
Nodes (15): _cellValue, _createWorkbook, exportAndShare, ExportFileShare, load, _questionColumns, questionsByVersion, records (+7 more)

### Community 16 - "summary_service.dart"
Cohesion: 0.11
Nodes (18): average, calculate, CheckboxOptionSummary, checkboxQuestions, CheckboxQuestionSummary, count, label, maximum (+10 more)

### Community 17 - "template_provider.dart"
Cohesion: 0.11
Nodes (14): createTemplate, duplicateTemplate, _error, getTemplate, isEmpty, load, _loading, _ownerUid (+6 more)

### Community 18 - "app_colors.dart"
Cohesion: 0.12
Nodes (16): AppColors, error, errorBg, ink, lime, line, muted, screen (+8 more)

### Community 19 - "app_database.dart"
Cohesion: 0.05
Nodes (39): activateUser, _canOpenSecureDatabase, clearActiveUser, close, _configure, _copyLegacyToSecure, _createEmptySecureDatabase, _createSchema (+31 more)

### Community 20 - "sync_service.dart"
Cohesion: 0.11
Nodes (13): attempted, deferred, failed, _firestore, _firestoreInstance, _questionToMap, queueAllLocalData, _records (+5 more)

### Community 21 - "sign_in_screen.dart"
Cohesion: 0.16
Nodes (11): AuthProvider, build, _signOut, build, createState, dispose, _emailController, _passwordController (+3 more)

### Community 22 - "sync_status_screen.dart"
Cohesion: 0.21
Nodes (9): SyncProvider, build, color, createState, initState, label, SyncStatusScreen, _SyncStatusScreenState (+1 more)

### Community 23 - "app_lock_gate.dart"
Cohesion: 0.11
Nodes (16): appLockService, _authAvailable, _authenticate, _authenticating, build, child, _continueWithoutLock, createState (+8 more)

### Community 24 - "win32_window.cpp"
Cohesion: 0.25
Nodes (3): WindowClassRegistrar, class_registered_, instance_

### Community 25 - "win32_window.cpp"
Cohesion: 0.21
Nodes (4): Win32Window::GetClientArea(), EnableNonClientDpiScaling, Scale(), Win32Window::Win32Window()

### Community 27 - "records_screen.dart"
Cohesion: 0.17
Nodes (12): build, createState, _formatDate, hasQuery, _matchesQuery, _query, RecordsScreen, _RecordsScreenState (+4 more)

### Community 28 - "Win32Window"
Cohesion: 0.15
Nodes (7): Win32Window::Destroy(), Win32Window::GetHandle(), Win32Window::Show(), Win32Window, child_content_, quit_on_close_, window_handle_

### Community 29 - "SyncLeaf: project rules"
Cohesion: 0.17
Nodes (11): Code rules, Design fixes (override the HTML), File map (fixed names), Mock data (Phase A), Models, Phases, Product, Routes (declare "new" before ":id" routes) (+3 more)

### Community 30 - "preview_screen.dart"
Cohesion: 0.17
Nodes (12): build, createState, _error, initState, _loading, _numberHint, _PreviewQuestion, PreviewScreen (+4 more)

### Community 31 - "app.dart"
Cohesion: 0.15
Nodes (7): appLockService, authProvider, build, createState, dispose, _router, AppLockService

### Community 32 - "settings_screen.dart"
Cohesion: 0.13
Nodes (13): _appLock, _appLockLoaded, _appLockSaving, _appLockService, createState, initState, _loadAppLock, onChanged (+5 more)

### Community 33 - "form_template.dart"
Cohesion: 0.18
Nodes (7): FormTemplate, id, name, questionCount, questions, recordCount, version

### Community 34 - "form_question.dart"
Cohesion: 0.18
Nodes (9): FormQuestion, id, label, max, min, options, QuestionType, required (+1 more)

### Community 35 - "manifest.json"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 36 - "form_record.dart"
Cohesion: 0.22
Nodes (6): answers, createdAt, FormRecord, id, templateId, templateVersion

### Community 37 - "firebase_options.dart"
Cohesion: 0.20
Nodes (6): android, DefaultFirebaseOptions, ios, macos, web, windows

### Community 39 - "main.dart"
Cohesion: 0.20
Nodes (4): authProvider, initialize, initializeApp, main

### Community 41 - "database_key_service.dart"
Cohesion: 0.17
Nodes (6): DatabaseKeyService, _generateKey, getOrCreateKey, _keyLength, _keyName, _storage

### Community 42 - "TemplateProvider"
Cohesion: 0.12
Nodes (15): TemplateProvider, _loadTemplate, _save, _loadTemplate, _loadTemplateName, _loadTemplate, build, createState (+7 more)

### Community 44 - "StatelessWidget"
Cohesion: 0.12
Nodes (16): _AgeStat, _SummaryBar, _QuestionEditor, _EmptyRecordsState, _AlwaysOnRow, _GroupTitle, _SwitchRow, _SyncStat (+8 more)

### Community 45 - "Point"
Cohesion: 0.50
Nodes (3): Point, x, y

### Community 46 - "State"
Cohesion: 0.27
Nodes (8): SyncLeafApp, _SyncLeafAppState, ExportSummaryScreen, _ExportSummaryScreenState, SettingsScreen, _SettingsScreenState, AppLockGate, _AppLockGateState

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
Cohesion: 0.10
Nodes (13): AppTheme, AppCard, build, child, padding, BrandLogo, build, compact (+5 more)

### Community 52 - "stat_box.dart"
Cohesion: 0.29
Nodes (5): build, icon, label, StatBox, value

### Community 53 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 54 - "SyncService"
Cohesion: 0.67
Nodes (3): SyncService, _CountingSyncService, _GatedSyncService

### Community 55 - "flutter_window.cpp"
Cohesion: 0.29
Nodes (3): FlutterWindow::OnCreate(), FlutterWindow::FlutterWindow(), Win32Window::OnCreate()

### Community 57 - "../models/form_record.dart"
Cohesion: 0.33
Nodes (4): SyncStatus, build, status, StatusTag

## Knowledge Gaps
- **524 isolated node(s):** `authProvider`, `appLockService`, `_router`, `createState`, `dispose` (+519 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 719 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **14 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Win32Window` connect `Win32Window` to `.MessageHandler`, `String?`, `FlutterWindow`, `Point`, `Size`, `flutter_window.cpp`, `win32_window.cpp`?**
  _High betweenness centrality (0.084) - this node is a cross-community bridge._
- **What connects `authProvider`, `appLockService`, `_router` to the rest of the system?**
  _524 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `GeneratedPluginRegistrant.swift` be split into smaller, more focused modules?**
  _Cohesion score 0.04964539007092199 - nodes in this community are weakly interconnected._
- **Why does `FlutterWindow` connect `FlutterWindow` to `String?`, `.MessageHandler`, `Win32Window`, `flutter_window.cpp`?**
  _High betweenness centrality (0.021) - this node is a cross-community bridge._
- **Should `form_builder_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.06666666666666667 - nodes in this community are weakly interconnected._
- **Why does `RecordRepository` connect `sync_provider_test.dart` to `sync_provider.dart`, `record_provider.dart`, `record_repository.dart`, `export_service.dart`, `sync_service.dart`?**
  _High betweenness centrality (0.016) - this node is a cross-community bridge._
- **Should `sync_provider.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.05128205128205128 - nodes in this community are weakly interconnected._