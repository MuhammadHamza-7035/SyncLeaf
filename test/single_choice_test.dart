import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/models/form_record.dart';
import 'package:syncleaf/services/question_validator.dart';
import 'package:syncleaf/services/summary_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  const choiceQuestion = FormQuestion(
    id: 'visit_type',
    label: 'Visit type',
    type: QuestionType.singleChoice,
    required: true,
    options: ['New visit', 'Follow-up'],
  );

  group('QuestionValidator', () {
    test('requires at least two non-empty unique options', () {
      expect(
        QuestionValidator.singleChoice(
          const FormQuestion(
            id: 'one',
            label: 'One',
            type: QuestionType.singleChoice,
            options: ['Only'],
          ),
        ),
        contains('at least 2 options'),
      );
      expect(
        QuestionValidator.singleChoice(
          const FormQuestion(
            id: 'empty',
            label: 'Empty',
            type: QuestionType.singleChoice,
            options: ['Yes', '  '],
          ),
        ),
        contains('Fill in every option'),
      );
      expect(
        QuestionValidator.singleChoice(
          const FormQuestion(
            id: 'duplicate',
            label: 'Duplicate',
            type: QuestionType.singleChoice,
            options: ['Yes', 'Yes'],
          ),
        ),
        contains('must be unique'),
      );
      expect(QuestionValidator.singleChoice(choiceQuestion), isNull);
      expect(
        QuestionValidator.singleChoice(
          const FormQuestion(
            id: 'text',
            label: 'Text',
            type: QuestionType.shortText,
          ),
        ),
        isNull,
      );
    });
  });

  group('repositories', () {
    late Directory directory;
    late AppDatabase database;
    late TemplateRepository templates;
    late RecordRepository records;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('syncleaf_choice_');
      database = AppDatabase(
        factory: databaseFactoryFfi,
        path: p.join(directory.path, 'choice.db'),
      );
      await database.activateUser('choice-test-user');
      templates = TemplateRepository(database: database);
      records = RecordRepository(database: database);
    });

    tearDown(() async {
      await database.close();
      await directory.delete(recursive: true);
    });

    test(
      'saves and loads a single choice question and String answer',
      () async {
        final template = await templates.createTemplate(
          id: 'choice-template',
          name: 'Choice template',
          questions: const [choiceQuestion],
        );
        expect(template.questions.single.type, QuestionType.singleChoice);
        expect(template.questions.single.options, ['New visit', 'Follow-up']);

        await records.createRecord(
          id: 'choice-record',
          templateId: template.id,
          templateVersion: template.version,
          answers: const {'visit_type': 'Follow-up'},
        );

        final saved = await records.getRecord(template.id, 'choice-record');
        expect(saved, isNotNull);
        expect(saved!.answers['visit_type'], 'Follow-up');
        expect(saved.answers['visit_type'], isA<String>());

        final details = await records.getRecordDetails(
          template.id,
          'choice-record',
        );
        expect(details?.questions.single.type, QuestionType.singleChoice);
      },
    );

    test(
      'loads templates and records written before single choice existed',
      () async {
        final db = await database.database;
        await db.insert('templates', {
          'id': 'legacy-template',
          'owner_uid': 'choice-test-user',
          'name': 'Legacy template',
          'current_version': 1,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
          'sync_status': 'synced',
          'deleted': 0,
        });
        await db.insert('template_versions', {
          'template_id': 'legacy-template',
          'owner_uid': 'choice-test-user',
          'version': 1,
          'questions_json': jsonEncode([
            {
              'id': 'full_name',
              'label': 'Full name',
              'type': 'shortText',
              'required': true,
              'options': [],
            },
            {
              'id': 'symptoms',
              'label': 'Symptoms',
              'type': 'checkboxes',
              'required': false,
              'options': ['Fever', 'Cough'],
            },
            {
              'id': 'mystery',
              'label': 'Mystery',
              'type': 'unknownFutureType',
              'required': false,
            },
          ]),
        });
        await records.createRecord(
          id: 'legacy-record',
          templateId: 'legacy-template',
          templateVersion: 1,
          answers: const {
            'full_name': 'Amina',
            'symptoms': ['Fever'],
          },
        );

        final template = await templates.getTemplate('legacy-template');
        expect(template, isNotNull);
        expect(template!.questions.map((question) => question.type), [
          QuestionType.shortText,
          QuestionType.checkboxes,
          QuestionType.shortText,
        ]);

        final details = await records.getRecordDetails(
          'legacy-template',
          'legacy-record',
        );
        expect(details, isNotNull);
        expect(details!.record.answers['full_name'], 'Amina');
      },
    );

    test(
      'changing options or type with records creates a new version',
      () async {
        final template = await templates.createTemplate(
          id: 'versioned-template',
          name: 'Versioned template',
          questions: const [choiceQuestion],
        );
        await records.createRecord(
          id: 'versioned-record',
          templateId: template.id,
          templateVersion: template.version,
          answers: const {'visit_type': 'New visit'},
        );

        final optionsChanged = await templates.saveTemplate(
          id: template.id,
          name: template.name,
          questions: const [
            FormQuestion(
              id: 'visit_type',
              label: 'Visit type',
              type: QuestionType.singleChoice,
              required: true,
              options: ['New visit', 'Follow-up', 'Referral'],
            ),
          ],
        );
        expect(optionsChanged.version, 2);

        final typeChanged = await templates.saveTemplate(
          id: template.id,
          name: template.name,
          questions: const [
            FormQuestion(
              id: 'visit_type',
              label: 'Visit type',
              type: QuestionType.shortText,
              required: true,
            ),
          ],
        );
        expect(typeChanged.version, 3);
        expect(await templates.getVersions(template.id), [1, 2, 3]);

        final versionOne = await templates.getQuestions(template.id, 1);
        expect(versionOne.single.options, ['New visit', 'Follow-up']);
        final versionTwo = await templates.getQuestions(template.id, 2);
        expect(versionTwo.single.options, [
          'New visit',
          'Follow-up',
          'Referral',
        ]);
      },
    );
  });

  group('SummaryService single choice', () {
    const service = SummaryService();

    FormRecord record(String id, int version, Map<String, Object?> answers) {
      return FormRecord(
        id: id,
        templateId: 'choice-template',
        templateVersion: version,
        answers: answers,
        createdAt: DateTime(2026, 11, 20),
        syncStatus: SyncStatus.pending,
      );
    }

    test('counts and percent per option across versions', () {
      final summary = service.calculate(
        records: [
          record('one', 1, const {'visit_type': 'New visit'}),
          record('two', 2, const {'visit_type': 'Referral'}),
          record('three', 2, const {'visit_type': 'Follow-up'}),
          record('four', 2, const {'visit_type': 'Follow-up'}),
        ],
        questionsByVersion: const {
          1: [choiceQuestion],
          2: [
            FormQuestion(
              id: 'visit_type',
              label: 'Visit type',
              type: QuestionType.singleChoice,
              required: true,
              options: ['New visit', 'Follow-up', 'Referral'],
            ),
          ],
        },
      );

      expect(summary.totalRecords, 4);
      final singleChoice = summary.singleChoiceQuestions.single;
      expect(singleChoice.label, 'Visit type');
      expect(singleChoice.options.map((option) => option.option), [
        'New visit',
        'Follow-up',
        'Referral',
      ]);
      expect(singleChoice.options.map((option) => option.count), [1, 2, 1]);
      expect(singleChoice.options.map((option) => option.percent), [
        25,
        50,
        25,
      ]);
    });

    test('handles type changes between versions without crashing', () {
      final summary = service.calculate(
        records: [
          record('one', 1, const {'visit_type': 'Yes'}),
          record('two', 2, const {'visit_type': 3}),
          record('three', 2, const {'visit_type': 'Follow-up'}),
        ],
        questionsByVersion: const {
          1: [
            FormQuestion(
              id: 'visit_type',
              label: 'Visit type',
              type: QuestionType.singleChoice,
              options: ['Yes', 'No'],
            ),
          ],
          2: [
            FormQuestion(
              id: 'visit_type',
              label: 'Visit type',
              type: QuestionType.checkboxes,
              options: ['Follow-up'],
            ),
          ],
        },
      );

      final singleChoice = summary.singleChoiceQuestions.single;
      expect(singleChoice.options.map((option) => option.option), [
        'Yes',
        'No',
      ]);
      expect(singleChoice.options.map((option) => option.count), [1, 0]);
      expect(singleChoice.options.map((option) => option.percent), [33, 0]);
      expect(summary.checkboxQuestions.single.options.single.count, 1);
    });
  });
}
