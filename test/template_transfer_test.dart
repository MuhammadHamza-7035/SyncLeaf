import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/models/form_record.dart';
import 'package:syncleaf/services/template_transfer_service.dart';

const _questions = [
  FormQuestion(
    id: 'full_name',
    label: 'Full name',
    type: QuestionType.shortText,
    required: true,
  ),
  FormQuestion(
    id: 'age',
    label: 'Age',
    type: QuestionType.number,
    required: true,
    min: 0,
    max: 120,
  ),
  FormQuestion(
    id: 'symptoms',
    label: 'Symptoms',
    type: QuestionType.checkboxes,
    options: ['Fever', 'Cough'],
  ),
  FormQuestion(
    id: 'visit_date',
    label: 'Visit date',
    type: QuestionType.date,
  ),
  FormQuestion(
    id: 'site',
    label: 'Site',
    type: QuestionType.singleChoice,
    required: true,
    options: ['Clinic', 'Community'],
  ),
];

Map<String, Object?> _questionJson({
  String id = 'full_name',
  String label = 'Full name',
  Object? type = 'shortText',
  bool required = false,
  List<Object?>? options,
  Object? min,
  Object? max,
}) => {
  'id': id,
  'label': label,
  'type': type,
  'required': required,
  'options': ?options,
  'min': ?min,
  'max': ?max,
};

Map<String, Object?> _document({
  Object? format = TemplateTransferService.format,
  Object? formatVersion = TemplateTransferService.formatVersion,
  Object? name = 'Imported form',
  Object? questions = const <Object?>[
    {
      'id': 'full_name',
      'label': 'Full name',
      'type': 'shortText',
      'required': true,
      'options': <String>[],
    },
  ],
}) => {
  'format': format,
  'formatVersion': formatVersion,
  'name': name,
  'questions': questions,
};

Matcher _rejectedWith(String message) => throwsA(
  isA<TemplateFileException>().having(
    (error) => error.message,
    'message',
    contains(message),
  ),
);

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late AppDatabase database;
  late TemplateRepository templates;
  late TemplateTransferService service;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('syncleaf_transfer_');
    database = AppDatabase(
      factory: databaseFactoryFfi,
      path: p.join(directory.path, 'transfer.db'),
    );
    await database.activateUser('transfer-test-user');
    templates = TemplateRepository(database: database);
    service = TemplateTransferService(
      temporaryDirectoryProvider: () async => directory,
      shareFile: (_) async {},
    );
    PendingTemplateImport.clear();
  });

  tearDown(() async {
    PendingTemplateImport.clear();
    await database.close();
    await directory.delete(recursive: true);
  });

  test('exports a template file and imports it back with a new identity', () async {
    final original = await templates.createTemplate(
      id: 'original-template',
      name: 'Clinic Visit',
      questions: _questions,
    );
    final file = await service.writeTemplateFile(original);
    expect(p.basename(file.path), 'Clinic Visit.syncleaf.json');

    final document =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    expect(
      document.keys,
      unorderedEquals(['format', 'formatVersion', 'name', 'questions']),
    );
    expect(document['format'], 'syncleaf-template');
    expect(document['formatVersion'], 1);
    expect(document['name'], 'Clinic Visit');
    expect(document['questions'], hasLength(_questions.length));

    final decoded = service.decodeBytes(await file.readAsBytes());
    expect(decoded.name, 'Clinic Visit');
    expect(decoded.questionCount, _questions.length);
    for (var index = 0; index < _questions.length; index++) {
      final expected = _questions[index];
      final actual = decoded.questions[index];
      expect(actual.id, expected.id);
      expect(actual.label, expected.label);
      expect(actual.type, expected.type);
      expect(actual.required, expected.required);
      expect(actual.options, expected.options);
      expect(actual.min, expected.min);
      expect(actual.max, expected.max);
    }

    // Import into a fresh account, as when another device receives the file.
    await database.activateUser('transfer-import-user');
    final imported = await templates.importTemplate(
      id: 'imported-template',
      name: decoded.name,
      questions: decoded.questions,
    );
    expect(imported.id, isNot(original.id));
    expect(imported.version, 1);
    expect(imported.name, 'Clinic Visit');
    expect(imported.questions, hasLength(_questions.length));

    final syncItems = await templates.getSyncItems();
    expect(syncItems, hasLength(1));
    expect(syncItems.single.id, imported.id);
    expect(syncItems.single.status, SyncStatus.pending);
  });

  test('imported templates get a numbered name when the name exists', () async {
    await templates.createTemplate(
      id: 'first-template',
      name: 'Household Survey',
      questions: _questions,
    );
    final first = await templates.importTemplate(
      id: 'imported-one',
      name: 'Household Survey',
      questions: _questions,
    );
    final second = await templates.importTemplate(
      id: 'imported-two',
      name: 'Household Survey',
      questions: _questions,
    );

    expect(first.name, 'Household Survey (imported)');
    expect(second.name, 'Household Survey (imported 2)');
    expect(first.version, 1);
    expect(second.version, 1);
  });

  test('rejects files larger than 1 MB', () {
    final bytes = Uint8List(TemplateTransferService.maxFileBytes + 1);
    expect(() => service.decodeBytes(bytes), _rejectedWith('larger than 1 MB'));
  });

  test('rejects bad JSON', () {
    expect(() => service.decode('{"format": '), _rejectedWith('not valid JSON'));
    expect(
      () => service.decodeBytes(Uint8List.fromList([0xff, 0xfe, 0xfd])),
      _rejectedWith('not valid JSON'),
    );
  });

  test('rejects a wrong format or format version', () {
    expect(
      () => service.decode(jsonEncode(_document(format: 'other-app'))),
      _rejectedWith('not a SyncLeaf template'),
    );
    expect(
      () => service.decode(jsonEncode(_document(formatVersion: 2))),
      _rejectedWith('not a SyncLeaf template'),
    );
  });

  test('rejects a blank name', () {
    expect(
      () => service.decode(jsonEncode(_document(name: '   '))),
      _rejectedWith('name is empty'),
    );
    expect(
      () => service.decode(jsonEncode(_document(name: null))),
      _rejectedWith('name is empty'),
    );
  });

  test('rejects 0 or more than 200 questions', () {
    expect(
      () => service.decode(jsonEncode(_document(questions: const []))),
      _rejectedWith('between 1 and 200 questions'),
    );
    final tooMany = List<Object?>.generate(
      TemplateTransferService.maxQuestions + 1,
      (index) => _questionJson(id: 'question_$index'),
    );
    expect(
      () => service.decode(jsonEncode(_document(questions: tooMany))),
      _rejectedWith('between 1 and 200 questions'),
    );
  });

  test('rejects an unknown field type', () {
    final document = _document(
      questions: [_questionJson(type: 'rating')],
    );
    expect(
      () => service.decode(jsonEncode(document)),
      _rejectedWith('unknown field type'),
    );
  });

  test('rejects duplicate question ids', () {
    final document = _document(
      questions: [
        _questionJson(id: 'full_name'),
        _questionJson(id: 'full_name', label: 'Name again'),
      ],
    );
    expect(
      () => service.decode(jsonEncode(document)),
      _rejectedWith('ids must be unique'),
    );
  });

  test('rejects checkboxes without options', () {
    final document = _document(
      questions: [_questionJson(type: 'checkboxes', options: const [])],
    );
    expect(
      () => service.decode(jsonEncode(document)),
      _rejectedWith('at least one option'),
    );
  });

  test('rejects single choice with under two options', () {
    for (final options in [
      const <Object?>[],
      const ['Only one'],
      const ['', '  '],
      const ['Same', 'Same'],
    ]) {
      final document = _document(
        questions: [_questionJson(type: 'singleChoice', options: options)],
      );
      expect(
        () => service.decode(jsonEncode(document)),
        _rejectedWith('at least two options'),
      );
    }
  });

  test('rejects a minimum greater than the maximum', () {
    final document = _document(
      questions: [_questionJson(type: 'number', min: 10, max: 5)],
    );
    expect(
      () => service.decode(jsonEncode(document)),
      _rejectedWith('minimum greater than its maximum'),
    );
  });

  test('a rejected file is not saved', () async {
    final before = await templates.getTemplates();
    expect(
      () => service.decode(jsonEncode(_document(name: '   '))),
      _rejectedWith('name is empty'),
    );
    expect(await templates.getTemplates(), hasLength(before.length));
  });
}
