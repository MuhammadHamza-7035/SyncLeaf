import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_record.dart';
import 'package:syncleaf/providers/record_provider.dart';
import 'package:syncleaf/providers/sync_provider.dart';
import 'package:syncleaf/services/restore_service.dart';
import 'package:syncleaf/services/sync_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('saving a record immediately refreshes pending sync state', () async {
    SharedPreferences.setMockInitialValues({
      'sync_retry_automatically': false,
      'sync_first_complete_sync-test-user': true,
      'restore_complete_sync-test-user': true,
    });
    final preferences = await SharedPreferences.getInstance();
    final directory = await Directory.systemTemp.createTemp('syncleaf_sync_');
    final database = AppDatabase(
      factory: databaseFactoryFfi,
      path: p.join(directory.path, 'sync.db'),
    );
    final ownerUid = 'sync-test-user';
    await database.activateUser(ownerUid);

    final recordRepository = RecordRepository(database: database);
    final templateRepository = TemplateRepository(database: database);
    final fakeSyncService = _CountingSyncService(
      recordRepository: recordRepository,
      templateRepository: templateRepository,
    );
    final syncProvider = SyncProvider(
      service: fakeSyncService,
      recordRepository: recordRepository,
      templateRepository: templateRepository,
      preferences: preferences,
      connectivityCheck: () async => [ConnectivityResult.none],
      connectivityChanges: const Stream.empty(),
    );
    final recordProvider = RecordProvider(repository: recordRepository)
      ..setActiveOwner(ownerUid)
      ..setLocalDataChangedCallback(syncProvider.localDataChanged);

    try {
      await syncProvider.setActiveOwner(ownerUid);
      await recordProvider.createRecord(
        templateId: 'patient-intake',
        templateVersion: 3,
        answers: const {'full_name': 'New local record', 'age': '29'},
      );

      expect(syncProvider.countFor(SyncStatus.pending), 1);
      expect(syncProvider.queue, hasLength(1));
      expect(syncProvider.queue.single.title, 'New local record');
      expect(fakeSyncService.uploadCalls, 0);
    } finally {
      syncProvider.dispose();
      recordProvider.dispose();
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test(
    'an edit during upload stays pending and gets one serial retry',
    () async {
      SharedPreferences.setMockInitialValues({
        'sync_retry_automatically': true,
        'sync_first_complete_sync-edit-user': true,
        'restore_complete_sync-edit-user': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final directory = await Directory.systemTemp.createTemp(
        'syncleaf_edit_sync_',
      );
      final database = AppDatabase(
        factory: databaseFactoryFfi,
        path: p.join(directory.path, 'sync.db'),
      );
      const ownerUid = 'sync-edit-user';
      await database.activateUser(ownerUid);
      final recordRepository = RecordRepository(database: database);
      final templateRepository = TemplateRepository(database: database);
      await recordRepository.createRecord(
        id: 'record-being-uploaded',
        templateId: 'patient-intake',
        templateVersion: 3,
        answers: const {'full_name': 'Before edit', 'age': '30'},
      );

      final fakeSyncService = _GatedSyncService(
        recordRepository: recordRepository,
        templateRepository: templateRepository,
      );
      final syncProvider = SyncProvider(
        service: fakeSyncService,
        recordRepository: recordRepository,
        templateRepository: templateRepository,
        preferences: preferences,
        connectivityCheck: () async => [ConnectivityResult.wifi],
        connectivityChanges: const Stream.empty(),
      );
      final recordProvider = RecordProvider(repository: recordRepository)
        ..setActiveOwner(ownerUid)
        ..setLocalDataChangedCallback(syncProvider.localDataChanged);

      try {
        await syncProvider.setActiveOwner(ownerUid);
        await fakeSyncService.firstUploadStarted.future;
        await recordProvider.updateRecord(
          templateId: 'patient-intake',
          recordId: 'record-being-uploaded',
          answers: const {'full_name': 'After edit', 'age': '31'},
        );
        fakeSyncService.releaseFirstUpload.complete();
        await fakeSyncService.followUpUploadFinished.future;
        await syncProvider.refresh();

        final record = await recordRepository.getRecord(
          'patient-intake',
          'record-being-uploaded',
        );
        expect(record?.answers['full_name'], 'After edit');
        expect(record?.syncStatus, SyncStatus.synced);
        expect(fakeSyncService.uploadCalls, 2);
        expect(fakeSyncService.maxConcurrentUploads, 1);
      } finally {
        syncProvider.dispose();
        recordProvider.dispose();
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
  test('a fresh uid never uploads before its restore completes', () async {
    SharedPreferences.setMockInitialValues({'sync_retry_automatically': false});
    final preferences = await SharedPreferences.getInstance();
    final directory = await Directory.systemTemp.createTemp(
      'syncleaf_restore_sync_',
    );
    final database = AppDatabase(
      factory: databaseFactoryFfi,
      path: p.join(directory.path, 'sync.db'),
    );
    const ownerUid = 'sync-fresh-user';
    await database.activateUser(ownerUid);
    final recordRepository = RecordRepository(database: database);
    final templateRepository = TemplateRepository(database: database);
    final fakeSyncService = _CountingSyncService(
      recordRepository: recordRepository,
      templateRepository: templateRepository,
    );
    final gatedRestoreService = _GatedRestoreService();
    final syncProvider = SyncProvider(
      service: fakeSyncService,
      restoreService: gatedRestoreService,
      recordRepository: recordRepository,
      templateRepository: templateRepository,
      preferences: preferences,
      connectivityCheck: () async => [ConnectivityResult.wifi],
      connectivityChanges: const Stream.empty(),
    );

    try {
      final configureOwner = syncProvider.setActiveOwner(ownerUid);
      await gatedRestoreService.restoreStarted.future;

      await syncProvider.retryNow();
      expect(fakeSyncService.uploadCalls, 0);
      expect(preferences.getBool('restore_complete_$ownerUid'), isNull);

      gatedRestoreService.release.complete();
      await configureOwner;

      expect(preferences.getBool('restore_complete_$ownerUid'), isTrue);
      expect(syncProvider.restoreComplete, isTrue);
      expect(syncProvider.restoreGeneration, 1);
      expect(
        syncProvider.lastRestoreReport?.summary,
        'Restored 0 templates, 0 records',
      );
      expect(gatedRestoreService.calls, 1);
    } finally {
      syncProvider.dispose();
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('the restore flag is set only after a successful restore', () async {
    SharedPreferences.setMockInitialValues({'sync_retry_automatically': false});
    final preferences = await SharedPreferences.getInstance();
    final directory = await Directory.systemTemp.createTemp(
      'syncleaf_restore_fail_',
    );
    final database = AppDatabase(
      factory: databaseFactoryFfi,
      path: p.join(directory.path, 'sync.db'),
    );
    const ownerUid = 'sync-restore-fail-user';
    await database.activateUser(ownerUid);
    final recordRepository = RecordRepository(database: database);
    final templateRepository = TemplateRepository(database: database);
    final fakeSyncService = _CountingSyncService(
      recordRepository: recordRepository,
      templateRepository: templateRepository,
    );
    final failingRestoreService = _FailingRestoreService();
    final syncProvider = SyncProvider(
      service: fakeSyncService,
      restoreService: failingRestoreService,
      recordRepository: recordRepository,
      templateRepository: templateRepository,
      preferences: preferences,
      connectivityCheck: () async => [ConnectivityResult.wifi],
      connectivityChanges: const Stream.empty(),
    );

    try {
      await syncProvider.setActiveOwner(ownerUid);

      expect(preferences.getBool('restore_complete_$ownerUid'), isNull);
      expect(syncProvider.restoreComplete, isFalse);
      expect(syncProvider.message, 'Connect to restore your cloud data');

      await syncProvider.retryNow();
      expect(fakeSyncService.uploadCalls, 0);
      expect(preferences.getBool('restore_complete_$ownerUid'), isNull);
      expect(failingRestoreService.calls, 2);
    } finally {
      syncProvider.dispose();
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}

class _GatedRestoreService extends CloudRestoreService {
  final Completer<void> restoreStarted = Completer<void>();
  final Completer<void> release = Completer<void>();
  int calls = 0;

  @override
  Future<RestoreReport> restore(String uid) async {
    calls++;
    if (!restoreStarted.isCompleted) restoreStarted.complete();
    await release.future;
    return const RestoreReport(templates: 0, records: 0);
  }
}

class _FailingRestoreService extends CloudRestoreService {
  int calls = 0;

  @override
  Future<RestoreReport> restore(String uid) async {
    calls++;
    throw StateError('Cloud is unreachable.');
  }
}

class _CountingSyncService extends SyncService {
  _CountingSyncService({
    required super.recordRepository,
    required super.templateRepository,
  });

  int uploadCalls = 0;

  @override
  Future<SyncReport> uploadPending(String uid) async {
    uploadCalls++;
    return const SyncReport(attempted: 0, succeeded: 0, failed: 0);
  }
}

class _GatedSyncService extends SyncService {
  _GatedSyncService({
    required RecordRepository recordRepository,
    required TemplateRepository templateRepository,
  }) : _records = recordRepository,
       super(
         recordRepository: recordRepository,
         templateRepository: templateRepository,
       );

  final RecordRepository _records;
  final Completer<void> firstUploadStarted = Completer<void>();
  final Completer<void> releaseFirstUpload = Completer<void>();
  final Completer<void> followUpUploadFinished = Completer<void>();
  int uploadCalls = 0;
  int _activeUploads = 0;
  int maxConcurrentUploads = 0;

  @override
  Future<SyncReport> uploadPending(String uid) async {
    uploadCalls++;
    _activeUploads++;
    if (_activeUploads > maxConcurrentUploads) {
      maxConcurrentUploads = _activeUploads;
    }
    try {
      final snapshot = await _records.getSyncItems();
      if (uploadCalls == 1) {
        firstUploadStarted.complete();
        await releaseFirstUpload.future;
      }

      var succeeded = 0;
      var deferred = 0;
      for (final item in snapshot) {
        final unchanged = await _records.setSyncStatus(
          item.record.id,
          SyncStatus.synced,
          expectedUpdatedAt: item.updatedAt,
        );
        if (unchanged) {
          succeeded++;
        } else {
          deferred++;
        }
      }
      if (uploadCalls == 2) followUpUploadFinished.complete();
      return SyncReport(
        attempted: snapshot.length,
        succeeded: succeeded,
        failed: 0,
        deferred: deferred,
      );
    } finally {
      _activeUploads--;
    }
  }
}
