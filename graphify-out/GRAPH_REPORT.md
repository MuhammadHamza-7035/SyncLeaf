# Graph Report - syncleaf  (2026-11-29)

## Corpus Check
- 83 files · ~27,247 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 52 file(s) not represented in the graph (top: .xcconfig 8, (none) 7, .xml 7)
- WARNING: 52 of 178 files seen (29%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 931 nodes · 1312 edges · 66 communities (53 shown, 13 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 17 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `5b894c42`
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
- export_service_test.dart
- win32_window.cpp
- .Create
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
- record_repository_test.dart
- TemplateProvider
- StatelessWidget
- app_buttons.dart
- package:flutter/material.dart
- State
- ../models/form_question.dart
- foundation_placeholder.dart
- main_shell.dart
- summary_service_test.dart
- app_card.dart
- stat_box.dart
- analysis_options.yaml
- screen_header.dart
- FlutterWindow::OnCreate
- ../theme/app_colors.dart
- ../models/form_record.dart
- MainActivity.kt
- syncleaf
- LaunchImage.imageset/README.md

## God Nodes (most connected - your core abstractions)
1. `Win32Window` - 27 edges
2. `TemplateProvider` - 21 edges
3. `dependencies` - 17 edges
4. `RecordProvider` - 15 edges
5. `FlutterWindow` - 12 edges
6. `SyncLeaf: project rules` - 11 edges
7. `AuthProvider` - 10 edges
8. `SyncProvider` - 9 edges
9. `WindowClassRegistrar` - 8 edges
10. `RecordRepository` - 7 edges

## Surprising Connections (you probably didn't know these)
- `_duplicate` --references--> `TemplateProvider`  [EXTRACTED]
  lib/screens/templates_screen.dart → lib/providers/template_provider.dart
- `_CountingSyncService` --inherits--> `SyncService`  [EXTRACTED]
  test/sync_provider_test.dart → lib/services/sync_service.dart
- `_GatedSyncService` --inherits--> `SyncService`  [EXTRACTED]
  test/sync_provider_test.dart → lib/services/sync_service.dart
- `wWinMain()` --calls--> `CreateAndAttachConsole()`  [INFERRED]
  windows/runner/main.cpp → windows/runner/utils.cpp
- `build` --references--> `AuthProvider`  [EXTRACTED]
  lib/screens/settings_screen.dart → lib/providers/auth_provider.dart

## Import Cycles
- None detected.

## Communities (66 total, 13 thin omitted)

### Community 0 - "GeneratedPluginRegistrant.swift"
Cohesion: 0.05
Nodes (20): cloud_firestore, Cocoa, connectivity_plus, firebase_auth, firebase_core, Flutter, FlutterMacOS, Foundation (+12 more)

### Community 1 - "form_builder_screen.dart"
Cohesion: 0.05
Nodes (39): addOption, _addQuestion, build, createState, _deleteQuestion, dispose, FormBuilderScreen, _FormBuilderScreenState (+31 more)

### Community 2 - "sync_provider.dart"
Cohesion: 0.05
Nodes (36): _configureOwner, _connectivity, _connectivityChanges, _connectivitySubscription, countFor, _counts, dispose, _error (+28 more)

### Community 3 - "auth_provider.dart"
Cohesion: 0.07
Nodes (22): _applyUser, _authErrorMessage, _authService, _database, dispose, email, _error, initialize (+14 more)

### Community 4 - "dependencies"
Cohesion: 0.06
Nodes (31): dependencies, cloud_firestore, connectivity_plus, cupertino_icons, excel, firebase_auth, firebase_core, flutter (+23 more)

### Community 5 - "my_application.cc"
Cohesion: 0.08
Nodes (14): fl_register_plugins(), main(), first_frame_cb(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line() (+6 more)

### Community 6 - "record_provider.dart"
Cohesion: 0.07
Nodes (28): createRecord, deleteRecord, detailError, _detailErrors, _details, detailsFor, _error, isLoadingDetail (+20 more)

### Community 7 - "new_record_screen.dart"
Cohesion: 0.07
Nodes (28): _answers, build, _buildQuestion, _controllers, createState, _dateFor, dispose, _disposeControllers (+20 more)

### Community 8 - "record_repository.dart"
Cohesion: 0.07
Nodes (28): clearDraft, createRecord, _database, deleted, deleteRecord, getCurrentTemplateVersion, getDraft, getQuestions (+20 more)

### Community 9 - "template_repository.dart"
Cohesion: 0.07
Nodes (26): createTemplate, currentVersion, _database, deleted, duplicateTemplate, getAllQuestions, getQuestions, getSyncItems (+18 more)

### Community 10 - "String?"
Cohesion: 0.11
Nodes (4): wWinMain(), CreateAndAttachConsole(), GetCommandLineArguments(), Utf8FromUtf16()

### Community 11 - "FlutterWindow"
Cohesion: 0.11
Nodes (6): FlutterWindow::OnDestroy(), FlutterWindow, flutter_controller_, FlutterWindow::FlutterWindow(), project_, Win32Window::OnDestroy()

### Community 12 - "export_summary_screen.dart"
Cohesion: 0.10
Nodes (17): build, createState, _data, _error, _export, _exporting, _exportService, initState (+9 more)

### Community 13 - "sync_provider_test.dart"
Cohesion: 0.11
Nodes (12): SyncService, _activeUploads, _CountingSyncService, firstUploadStarted, followUpUploadFinished, _GatedSyncService, main, maxConcurrentUploads (+4 more)

### Community 14 - "record_detail_screen.dart"
Cohesion: 0.13
Nodes (18): RecordProvider, _save, _scheduleDraftSave, build, _confirmDelete, createState, _deleting, _displayValue (+10 more)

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
Cohesion: 0.11
Nodes (16): AppColors, error, errorBg, ink, lime, line, muted, screen (+8 more)

### Community 19 - "app_database.dart"
Cohesion: 0.12
Nodes (11): activateUser, clearActiveUser, close, _database, _factory, instance, _open, _ownerUid (+3 more)

### Community 20 - "sync_service.dart"
Cohesion: 0.12
Nodes (14): TemplateRepository, attempted, deferred, failed, _firestore, _firestoreInstance, _questionToMap, queueAllLocalData (+6 more)

### Community 21 - "sign_in_screen.dart"
Cohesion: 0.16
Nodes (10): AuthProvider, _signOut, build, createState, dispose, _emailController, _passwordController, _passwordVisible (+2 more)

### Community 22 - "sync_status_screen.dart"
Cohesion: 0.17
Nodes (11): SyncProvider, build, build, color, createState, initState, label, _SyncStat (+3 more)

### Community 24 - "win32_window.cpp"
Cohesion: 0.16
Nodes (5): Win32Window::Show(), EnableNonClientDpiScaling, WindowClassRegistrar, class_registered_, instance_

### Community 25 - ".Create"
Cohesion: 0.14
Nodes (8): Scale(), Point, x, y, Size, height, width, Win32Window::Win32Window()

### Community 27 - "records_screen.dart"
Cohesion: 0.17
Nodes (12): build, createState, _formatDate, hasQuery, _matchesQuery, _query, RecordsScreen, _RecordsScreenState (+4 more)

### Community 28 - "Win32Window"
Cohesion: 0.17
Nodes (6): Win32Window::Destroy(), Win32Window::GetClientArea(), Win32Window, child_content_, quit_on_close_, window_handle_

### Community 29 - "SyncLeaf: project rules"
Cohesion: 0.17
Nodes (11): Code rules, Design fixes (override the HTML), File map (fixed names), Mock data (Phase A), Models, Phases, Product, Routes (declare "new" before ":id" routes) (+3 more)

### Community 30 - "preview_screen.dart"
Cohesion: 0.18
Nodes (11): build, createState, _error, initState, _loading, _numberHint, PreviewScreen, _PreviewScreenState (+3 more)

### Community 31 - "app.dart"
Cohesion: 0.18
Nodes (5): authProvider, build, createState, dispose, _router

### Community 32 - "settings_screen.dart"
Cohesion: 0.18
Nodes (7): _appLock, createState, onChanged, _signingOut, subtitle, title, value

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
Cohesion: 0.20
Nodes (7): answers, createdAt, FormRecord, id, SyncStatus, templateId, templateVersion

### Community 37 - "firebase_options.dart"
Cohesion: 0.20
Nodes (6): android, DefaultFirebaseOptions, ios, macos, web, windows

### Community 39 - "main.dart"
Cohesion: 0.22
Nodes (4): authProvider, initialize, initializeApp, main

### Community 41 - "record_repository_test.dart"
Cohesion: 0.22
Nodes (6): AppDatabase, RecordRepository, database, directory, main, repository

### Community 42 - "TemplateProvider"
Cohesion: 0.22
Nodes (9): TemplateProvider, _loadTemplate, _save, _initialize, NewRecordScreen, _NewRecordScreenState, _loadTemplate, _loadTemplateName (+1 more)

### Community 43 - "StatelessWidget"
Cohesion: 0.22
Nodes (8): _AgeStat, _SummaryBar, _QuestionEditor, _PreviewQuestion, _EmptyRecordsState, _AlwaysOnRow, _GroupTitle, _SwitchRow

### Community 44 - "app_buttons.dart"
Cohesion: 0.22
Nodes (7): AppLimeButton, AppPrimaryButton, AppSecondaryButton, build, icon, label, onPressed

### Community 46 - "State"
Cohesion: 0.32
Nodes (6): SyncLeafApp, _SyncLeafAppState, ExportSummaryScreen, _ExportSummaryScreenState, SettingsScreen, _SettingsScreenState

### Community 47 - "../models/form_question.dart"
Cohesion: 0.25
Nodes (5): mockRecords, mockSummary, mockSyncCounts, mockTemplates, patientIntakeQuestions

### Community 48 - "foundation_placeholder.dart"
Cohesion: 0.25
Nodes (5): build, description, detail, FoundationPlaceholder, title

### Community 49 - "main_shell.dart"
Cohesion: 0.25
Nodes (5): build, currentLocation, MainShell, navigationShell, _selectDestination

### Community 50 - "summary_service_test.dart"
Cohesion: 0.25
Nodes (4): main, service, versionOneQuestions, versionTwoQuestions

### Community 51 - "app_card.dart"
Cohesion: 0.29
Nodes (4): AppCard, build, child, padding

### Community 52 - "stat_box.dart"
Cohesion: 0.29
Nodes (5): build, icon, label, StatBox, value

### Community 53 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 54 - "screen_header.dart"
Cohesion: 0.33
Nodes (5): build, ScreenHeader, subtitle, title, trailing

### Community 55 - "FlutterWindow::OnCreate"
Cohesion: 0.40
Nodes (3): RegisterPlugins(), FlutterWindow::OnCreate(), Win32Window::OnCreate()

### Community 56 - "../theme/app_colors.dart"
Cohesion: 0.40
Nodes (3): BrandLogo, build, compact

### Community 57 - "../models/form_record.dart"
Cohesion: 0.40
Nodes (3): build, status, StatusTag

## Knowledge Gaps
- **450 isolated node(s):** `authProvider`, `_router`, `createState`, `dispose`, `build` (+445 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 626 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **13 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Win32Window` connect `Win32Window` to `.MessageHandler`, `String?`, `FlutterWindow`, `FlutterWindow::OnCreate`, `win32_window.cpp`, `.Create`?**
  _High betweenness centrality (0.062) - this node is a cross-community bridge._
- **What connects `authProvider`, `_router`, `createState` to the rest of the system?**
  _450 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `GeneratedPluginRegistrant.swift` be split into smaller, more focused modules?**
  _Cohesion score 0.05217391304347826 - nodes in this community are weakly interconnected._
- **Why does `RecordRepository` connect `record_repository_test.dart` to `sync_provider.dart`, `record_provider.dart`, `record_repository.dart`, `sync_provider_test.dart`, `export_service.dart`, `sync_service.dart`?**
  _High betweenness centrality (0.023) - this node is a cross-community bridge._
- **Should `form_builder_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.04756871035940803 - nodes in this community are weakly interconnected._
- **Why does `FlutterWindow` connect `FlutterWindow` to `String?`, `Win32Window`, `FlutterWindow::OnCreate`?**
  _High betweenness centrality (0.019) - this node is a cross-community bridge._
- **Should `sync_provider.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.05 - nodes in this community are weakly interconnected._