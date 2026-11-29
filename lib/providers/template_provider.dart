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

  List<FormTemplate> get templates => List.unmodifiable(_templates);
  bool get loading => _loading;
  String? get error => _error;
  bool get isEmpty => !_loading && _error == null && _templates.isEmpty;

  void setActiveOwner(String? ownerUid) {
    if (_ownerUid == ownerUid) return;
    _ownerUid = ownerUid;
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
    if (_ownerUid == null) {
      _templates = [];
      _loading = false;
      notifyListeners();
      return;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _templates = await _repository.getTemplates();
    } catch (error) {
      _error = 'Could not load templates. $error';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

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
    try {
      final template = await _repository.createTemplate(
        id: _uuid.v4(),
        name: name,
        questions: questions,
      );
      await _onLocalDataChanged?.call();
      await load();
      return template;
    } catch (error) {
      _error = 'Could not create template. $error';
      notifyListeners();
      return null;
    }
  }

  Future<FormTemplate?> saveTemplate({
    required String id,
    required String name,
    required List<FormQuestion> questions,
  }) async {
    try {
      final template = await _repository.saveTemplate(
        id: id,
        name: name,
        questions: questions,
      );
      await _onLocalDataChanged?.call();
      await load();
      return template;
    } catch (error) {
      _error = 'Could not save template. $error';
      notifyListeners();
      return null;
    }
  }

  Future<FormTemplate?> duplicateTemplate(FormTemplate source) async {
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
