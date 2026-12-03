import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/repositories/template_repository.dart';
import '../models/form_question.dart';
import '../models/form_template.dart';

class TemplateProvider extends ChangeNotifier {
  TemplateProvider({TemplateRepository? repository})
    : _repository = repository ?? TemplateRepository();

  final TemplateRepository _repository;
  final Uuid _uuid = const Uuid();

  List<FormTemplate> _templates = [];
  String? _ownerUid;
  Future<void> Function()? _onLocalDataChanged;
  bool _loading = false;
  String? _error;
  int _generation = 0;
  int _restoreGeneration = 0;

  List<FormTemplate> get templates => List.unmodifiable(_templates);
  bool get loading => _loading;
  String? get error => _error;
  bool get isEmpty => !_loading && _error == null && _templates.isEmpty;

  void applyRestoreGeneration(int generation) {
    if (_restoreGeneration == generation) return;
    _restoreGeneration = generation;
    if (_ownerUid != null) unawaited(load());
  }

  void setActiveOwner(String? ownerUid) {
    if (_ownerUid == ownerUid) return;
    _ownerUid = ownerUid;
    _generation++;
    _templates = [];
    _error = null;
    if (ownerUid == null) {
      _loading = false;
      notifyListeners();
      return;
    }
    unawaited(load());
  }

  void setLocalDataChangedCallback(Future<void> Function() callback) {
    _onLocalDataChanged = callback;
  }

  Future<void> load() async {
    final ownerUid = _ownerUid;
    final generation = ++_generation;
    if (ownerUid == null) {
      _templates = [];
      _loading = false;
      notifyListeners();
      return;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final templates = await _repository.getTemplates();
      if (!_isCurrent(ownerUid, generation)) return;
      _templates = templates;
    } catch (error) {
      if (!_isCurrent(ownerUid, generation)) return;
      _error = 'Could not load templates. $error';
    } finally {
      if (_isCurrent(ownerUid, generation)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  bool _isCurrent(String ownerUid, int generation) =>
      ownerUid == _ownerUid && generation == _generation;

  Future<FormTemplate?> getTemplate(String id) async {
    try {
      return await _repository.getTemplate(id);
    } catch (error) {
      _error = 'Could not load template. $error';
      notifyListeners();
      return null;
    }
  }

  Future<FormTemplate?> createTemplate({
    required String name,
    required List<FormQuestion> questions,
  }) async {
    _error = null;
    try {
      final template = await _repository.createTemplate(
        id: _uuid.v4(),
        name: name,
        questions: questions,
      );
      await _onLocalDataChanged?.call();
      await load();
      return template;
    } on TemplateNameException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    } catch (error) {
      _error = 'Could not create template. $error';
      notifyListeners();
      return null;
    }
  }

  Future<FormTemplate?> importTemplate({
    required String name,
    required List<FormQuestion> questions,
  }) async {
    _error = null;
    try {
      final template = await _repository.importTemplate(
        id: _uuid.v4(),
        name: name,
        questions: questions,
      );
      await _onLocalDataChanged?.call();
      await load();
      return template;
    } on TemplateNameException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    } catch (error) {
      _error = 'Could not import template. $error';
      notifyListeners();
      return null;
    }
  }

  Future<FormTemplate?> saveTemplate({
    required String id,
    required String name,
    required List<FormQuestion> questions,
  }) async {
    _error = null;
    try {
      final template = await _repository.saveTemplate(
        id: id,
        name: name,
        questions: questions,
      );
      await _onLocalDataChanged?.call();
      await load();
      return template;
    } on TemplateNameException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    } catch (error) {
      _error = 'Could not save template. $error';
      notifyListeners();
      return null;
    }
  }

  Future<FormTemplate?> renameTemplate({
    required String id,
    required String name,
  }) async {
    _error = null;
    try {
      final template = await _repository.renameTemplate(id: id, name: name);
      if (template == null) {
        _error = 'Not found';
        notifyListeners();
        return null;
      }
      await _onLocalDataChanged?.call();
      await load();
      return template;
    } on TemplateNameException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    } catch (error) {
      _error = 'Could not rename template. $error';
      notifyListeners();
      return null;
    }
  }

  Future<bool> deleteTemplate(String id) async {
    _error = null;
    try {
      final deleted = await _repository.deleteTemplate(id);
      if (!deleted) {
        _error = 'Not found';
        notifyListeners();
        return false;
      }
      await _onLocalDataChanged?.call();
      await load();
      return true;
    } catch (error) {
      _error = 'Could not delete template. $error';
      notifyListeners();
      return false;
    }
  }

  Future<FormTemplate?> duplicateTemplate(FormTemplate source) async {
    _error = null;
    try {
      final duplicate = await _repository.duplicateTemplate(source);
      await _onLocalDataChanged?.call();
      await load();
      return duplicate;
    } catch (error) {
      _error = 'Could not duplicate template. $error';
      notifyListeners();
      return null;
    }
  }
}
