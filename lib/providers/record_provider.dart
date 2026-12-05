import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/repositories/record_repository.dart';
import '../models/form_question.dart';
import '../models/form_record.dart';

class RecordProvider extends ChangeNotifier {
  RecordProvider({RecordRepository? repository})
    : _repository = repository ?? RecordRepository();

  final RecordRepository _repository;
  final Uuid _uuid = const Uuid();
  final Map<String, List<FormRecord>> _recordsByTemplate = {};
  final Map<String, Map<String, String>> _titlesByTemplate = {};
  final Map<String, RecordDetails> _details = {};
  final Set<String> _loadingTemplates = {};
  final Set<String> _loadingRecords = {};
  final Map<String, String> _listErrors = {};
  final Map<String, String> _detailErrors = {};
  String? _ownerUid;
  Future<void> Function()? _onLocalDataChanged;
  String? _error;
  int _restoreGeneration = 0;

  String? get error => _error;

  String? get activeUid => _ownerUid;

  void applyRestoreGeneration(int generation) {
    if (_restoreGeneration == generation) return;
    _restoreGeneration = generation;
    final templateIds = _recordsByTemplate.keys.toList(growable: false);
    _details.clear();
    _detailErrors.clear();
    for (final templateId in templateIds) {
      unawaited(loadRecords(templateId));
    }
  }

  List<FormRecord> recordsFor(String templateId) =>
      List.unmodifiable(_recordsByTemplate[templateId] ?? const []);

  bool isLoadingRecords(String templateId) =>
      _loadingTemplates.contains(templateId);

  String? recordsError(String templateId) => _listErrors[templateId];

  String titleFor(String templateId, String recordId) =>
      _titlesByTemplate[templateId]?[recordId] ?? 'Untitled record';

  RecordDetails? detailsFor(String recordId) => _details[recordId];

  bool isLoadingDetail(String recordId) => _loadingRecords.contains(recordId);

  String? detailError(String recordId) => _detailErrors[recordId];

  void setActiveOwner(String? ownerUid) {
    if (_ownerUid == ownerUid) return;
    _ownerUid = ownerUid;
    _recordsByTemplate.clear();
    _titlesByTemplate.clear();
    _details.clear();
    _loadingTemplates.clear();
    _loadingRecords.clear();
    _listErrors.clear();
    _detailErrors.clear();
    _error = null;
    notifyListeners();
  }

  void setLocalDataChangedCallback(Future<void> Function() callback) {
    _onLocalDataChanged = callback;
  }

  Future<void> loadRecords(String templateId) async {
    final ownerUid = _ownerUid;
    _loadingTemplates.add(templateId);
    _listErrors.remove(templateId);
    notifyListeners();
    try {
      final records = await _repository.getRecords(templateId);
      final titles = <String, String>{};
      for (final record in records) {
        titles[record.id] = await _repository.getTitle(record);
      }
      if (ownerUid != _ownerUid) return;
      _recordsByTemplate[templateId] = records;
      _titlesByTemplate[templateId] = titles;
    } catch (error) {
      if (ownerUid != _ownerUid) return;
      _listErrors[templateId] = 'Could not load records. $error';
    } finally {
      _loadingTemplates.remove(templateId);
      notifyListeners();
    }
  }

  Future<RecordDetails?> loadDetail(String templateId, String recordId) async {
    final ownerUid = _ownerUid;
    _loadingRecords.add(recordId);
    _detailErrors.remove(recordId);
    notifyListeners();
    try {
      final details = await _repository.getRecordDetails(templateId, recordId);
      if (ownerUid != _ownerUid) return null;
      if (details == null) {
        _details.remove(recordId);
        _detailErrors[recordId] = 'Not found';
      } else {
        _details[recordId] = details;
      }
      return details;
    } catch (error) {
      if (ownerUid != _ownerUid) return null;
      _detailErrors[recordId] = 'Could not load record. $error';
      return null;
    } finally {
      _loadingRecords.remove(recordId);
      notifyListeners();
    }
  }

  Future<Map<String, Object?>?> restoreDraft(String templateId) async {
    final ownerUid = _ownerUid;
    try {
      final draft = await _repository.getDraft(templateId);
      if (ownerUid != _ownerUid) return null;
      return draft;
    } catch (error) {
      if (ownerUid != _ownerUid) return null;
      _error = 'Could not restore draft. $error';
      notifyListeners();
      return null;
    }
  }

  Future<void> saveDraft(
    String templateId,
    Map<String, Object?> answers,
  ) async {
    try {
      await _repository.saveDraft(templateId, answers);
      _error = null;
    } catch (error) {
      _error = 'Could not save draft. $error';
    }
    notifyListeners();
  }

  Future<FormRecord?> createRecord({
    required String templateId,
    required int templateVersion,
    required Map<String, Object?> answers,
  }) async {
    try {
      final record = await _repository.createRecord(
        id: _uuid.v4(),
        templateId: templateId,
        templateVersion: templateVersion,
        answers: answers,
      );
      _error = null;
      await _onLocalDataChanged?.call();
      await loadRecords(templateId);
      return record;
    } catch (error) {
      _error = 'Could not save record. $error';
      notifyListeners();
      return null;
    }
  }

  Future<FormRecord?> updateRecord({
    required String templateId,
    required String recordId,
    required Map<String, Object?> answers,
  }) async {
    try {
      final record = await _repository.updateRecord(
        templateId: templateId,
        recordId: recordId,
        answers: answers,
      );
      _error = null;
      await _onLocalDataChanged?.call();
      await loadRecords(templateId);
      await loadDetail(templateId, recordId);
      return record;
    } catch (error) {
      _error = 'Could not update record. $error';
      notifyListeners();
      return null;
    }
  }

  Future<bool> deleteRecord({
    required String templateId,
    required String recordId,
  }) async {
    try {
      await _repository.deleteRecord(templateId, recordId);
      await _onLocalDataChanged?.call();
      _details.remove(recordId);
      _detailErrors.remove(recordId);
      await loadRecords(templateId);
      _error = null;
      return true;
    } catch (error) {
      _error = 'Could not delete record. $error';
      notifyListeners();
      return false;
    }
  }

  List<FormQuestion> questionsFor(FormRecord record) =>
      _details[record.id]?.questions ?? const [];
}
