import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/repositories/record_repository.dart';
import '../data/repositories/template_repository.dart';
import '../models/form_record.dart';
import '../services/sync_service.dart';

class SyncQueueItem {
  const SyncQueueItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.isTemplate,
  });

  final String id;
  final String title;
  final String subtitle;
  final SyncStatus status;
  final bool isTemplate;
}

class SyncProvider extends ChangeNotifier {
  SyncProvider({
    SyncService? service,
    Connectivity? connectivity,
    this._connectivityCheck,
    this._connectivityChanges,
    RecordRepository? recordRepository,
    TemplateRepository? templateRepository,
    this._preferences,
  }) : _service = service ?? SyncService(),
       _connectivity = connectivity ?? Connectivity(),
       _records = recordRepository ?? RecordRepository(),
       _templates = templateRepository ?? TemplateRepository();

  static const _retryPreferenceKey = 'sync_retry_automatically';
  static const _firstSyncPrefix = 'sync_first_complete_';

  final SyncService _service;
  final Connectivity _connectivity;
  final Future<List<ConnectivityResult>> Function()? _connectivityCheck;
  final Stream<List<ConnectivityResult>>? _connectivityChanges;
  final RecordRepository _records;
  final TemplateRepository _templates;
  SharedPreferences? _preferences;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  String? _ownerUid;
  bool _isOnline = false;
  bool _retryAutomatically = true;
  bool _syncing = false;
  bool _syncAgain = false;
  String? _message;
  String? _error;
  List<SyncQueueItem> _queue = [];
  Map<SyncStatus, int> _counts = {
    SyncStatus.pending: 0,
    SyncStatus.synced: 0,
    SyncStatus.failed: 0,
  };

  bool get isOnline => _isOnline;
  bool get retryAutomatically => _retryAutomatically;
  bool get syncing => _syncing;
  String? get message => _message;
  String? get error => _error;
  List<SyncQueueItem> get queue => List.unmodifiable(_queue);
  int countFor(SyncStatus status) => _counts[status] ?? 0;

  Future<void> setActiveOwner(String? ownerUid) async {
    if (_ownerUid == ownerUid) return;
    _ownerUid = ownerUid;
    await _configureOwner(ownerUid);
  }

  Future<void> _configureOwner(String? ownerUid) async {
    try {
      await _connectivitySubscription?.cancel();
      _connectivitySubscription = null;
      _queue = [];
      _counts = {
        SyncStatus.pending: 0,
        SyncStatus.synced: 0,
        SyncStatus.failed: 0,
      };
      _isOnline = false;
      _message = null;
      _error = null;
      notifyListeners();

      final preferences = await _getPreferences();
      _retryAutomatically = preferences.getBool(_retryPreferenceKey) ?? true;
      if (ownerUid == null || ownerUid != _ownerUid) {
        notifyListeners();
        return;
      }

      final firstSyncComplete =
          preferences.getBool('$_firstSyncPrefix$ownerUid') ?? false;
      if (!firstSyncComplete) await _service.queueAllLocalData();
      if (ownerUid != _ownerUid) return;
      _connectivitySubscription =
          (_connectivityChanges ?? _connectivity.onConnectivityChanged).listen(
            _onConnectivityChanged,
            onError: (Object error) {
              _error = 'Could not monitor connectivity. $error';
              notifyListeners();
            },
          );
      await _refreshConnection();
      if (ownerUid != _ownerUid) return;
      await refresh();
      if (_isOnline && _retryAutomatically) {
        unawaited(_requestSync(automatic: true));
      }
    } catch (error) {
      _error = 'Could not prepare local uploads. $error';
      notifyListeners();
    }
  }

  Future<SharedPreferences> _getPreferences() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<void> _onConnectivityChanged(List<ConnectivityResult> results) async {
    final wasOnline = _isOnline;
    _isOnline = results.any((result) => result != ConnectivityResult.none);
    notifyListeners();
    if (!wasOnline && _isOnline && _retryAutomatically) {
      await _requestSync(automatic: true);
    }
  }

  Future<void> _refreshConnection() async {
    final results =
        await (_connectivityCheck?.call() ?? _connectivity.checkConnectivity());
    _isOnline = results.any((result) => result != ConnectivityResult.none);
    notifyListeners();
  }

  Future<void> setRetryAutomatically(bool value) async {
    _retryAutomatically = value;
    notifyListeners();
    try {
      final preferences = await _getPreferences();
      await preferences.setBool(_retryPreferenceKey, value);
      if (value && _isOnline && _ownerUid != null) {
        await _requestSync(automatic: true);
      }
    } catch (error) {
      _error = 'Could not save the sync preference. $error';
      notifyListeners();
    }
  }

  Future<void> localDataChanged() async {
    final ownerUid = _ownerUid;
    if (ownerUid == null) return;
    await refresh();
    if (_ownerUid != ownerUid || !_retryAutomatically) return;
    unawaited(_requestSync(automatic: true));
  }

  Future<void> refresh() async {
    final ownerUid = _ownerUid;
    if (ownerUid == null) return;
    try {
      final templateCounts = await _templates.syncCounts();
      final recordCounts = await _records.syncCounts();
      if (_ownerUid != ownerUid) return;
      _counts = {
        for (final status in SyncStatus.values)
          status: (templateCounts[status] ?? 0) + (recordCounts[status] ?? 0),
      };

      final templateItems = await _templates.getSyncItems();
      final recordItems = await _records.getSyncItems();
      if (_ownerUid != ownerUid) return;
      _queue = [
        for (final template in templateItems)
          SyncQueueItem(
            id: template.id,
            title: template.name,
            subtitle: 'Form template',
            status: template.status,
            isTemplate: true,
          ),
        for (final item in recordItems)
          SyncQueueItem(
            id: item.record.id,
            title: item.title,
            subtitle: item.deleted
                ? 'Deleted record'
                : 'Record · template version ${item.record.templateVersion}',
            status: item.record.syncStatus,
            isTemplate: false,
          ),
      ];
      _error = null;
    } catch (error) {
      _error = 'Could not refresh sync status. $error';
    }
    notifyListeners();
  }

  Future<void> retryNow() => _requestSync(automatic: false);

  Future<void> _requestSync({required bool automatic}) async {
    final ownerUid = _ownerUid;
    if (ownerUid == null || (automatic && !_retryAutomatically)) return;
    if (_syncing) {
      _syncAgain = true;
      return;
    }

    _syncing = true;
    _message = 'Checking connection...';
    _error = null;
    notifyListeners();
    try {
      do {
        _syncAgain = false;
        if (_ownerUid != ownerUid || (automatic && !_retryAutomatically)) {
          break;
        }
        await _refreshConnection();
        if (!_isOnline) {
          _message = 'Offline. Local changes remain safely queued.';
          _syncAgain = false;
          break;
        }

        _message = 'Uploading local changes...';
        notifyListeners();
        final report = await _service.uploadPending(ownerUid);
        await refresh();
        if (report.failed == 0 && report.deferred == 0 && _queue.isEmpty) {
          final preferences = await _getPreferences();
          await preferences.setBool('$_firstSyncPrefix$ownerUid', true);
        }
        if (report.failed > 0) {
          _message =
              '${report.succeeded} uploaded; ${report.failed} failed. Retry when connected.';
        } else if (report.deferred > 0) {
          _message =
              'A change arrived during upload; sending the latest version.';
        } else {
          _message = report.attempted == 0
              ? 'Everything is up to date.'
              : '${report.succeeded} item${report.succeeded == 1 ? '' : 's'} uploaded.';
        }
      } while (_syncAgain &&
          _ownerUid == ownerUid &&
          (!automatic || _retryAutomatically));
    } catch (error) {
      _error = 'Sync failed. Local data is still safe. $error';
      _message = null;
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    unawaited(_connectivitySubscription?.cancel());
    super.dispose();
  }
}
