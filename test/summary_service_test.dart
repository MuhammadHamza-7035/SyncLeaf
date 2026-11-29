import 'package:flutter_test/flutter_test.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/models/form_record.dart';
import 'package:syncleaf/services/summary_service.dart';

void main() {
  const service = SummaryService();
  const versionOneQuestions = [
    FormQuestion(
      id: 'symptoms',
      label: 'Symptoms',
      type: QuestionType.checkboxes,
      options: ['Fever', 'Cough', 'Headache'],
    ),
    FormQuestion(id: 'age', label: 'Age', type: QuestionType.number),
  ];
  const versionTwoQuestions = [
    FormQuestion(
      id: 'symptoms',
      label: 'Symptoms',
      type: QuestionType.checkboxes,
      options: ['Fever', 'Cough', 'Headache', 'Joint pain'],
    ),
    FormQuestion(id: 'age', label: 'Age', type: QuestionType.number),
  ];

  test('summarizes per-option counts and rounded number statistics', () {
    final summary = service.calculate(
      records: [
        FormRecord(
          id: 'one',
          templateId: 'patient-intake',
          templateVersion: 1,
          answers: const {
            'symptoms': ['Fever', 'Cough'],
            'age': 30,
          },
          createdAt: DateTime(2026, 11, 20),
          syncStatus: SyncStatus.pending,
        ),
        FormRecord(
          id: 'two',
          templateId: 'patient-intake',
          templateVersion: 2,
          answers: const {
            'symptoms': ['Fever', 'Joint pain'],
          },
          createdAt: DateTime(2026, 11, 21),
          syncStatus: SyncStatus.pending,
        ),
        FormRecord(
          id: 'three',
          templateId: 'patient-intake',
          templateVersion: 2,
          answers: const {
            'symptoms': ['Headache', 'Joint pain'],
            'age': '44',
          },
          createdAt: DateTime(2026, 11, 22),
          syncStatus: SyncStatus.pending,
        ),
      ],
      questionsByVersion: const {
        1: versionOneQuestions,
        2: versionTwoQuestions,
      },
    );

    expect(summary.totalRecords, 3);
    final options = summary.checkboxQuestions.single.options;
    expect(options.map((option) => option.option), [
      'Fever',
      'Cough',
      'Headache',
      'Joint pain',
    ]);
    expect(options.map((option) => option.count), [2, 1, 1, 2]);
    expect(options.map((option) => option.percent), [67, 33, 33, 67]);
    expect(summary.numberQuestions.single.average, 37);
    expect(summary.numberQuestions.single.minimum, 30);
    expect(summary.numberQuestions.single.maximum, 44);
  });

  test('handles no records and missing answers', () {
    final emptySummary = service.calculate(
      records: const [],
      questionsByVersion: const {1: versionOneQuestions},
    );
    expect(emptySummary.totalRecords, 0);
    expect(
      emptySummary.checkboxQuestions.single.options.every(
        (option) => option.count == 0 && option.percent == 0,
      ),
      isTrue,
    );
    expect(emptySummary.numberQuestions.single.average, isNull);
    expect(emptySummary.numberQuestions.single.minimum, isNull);
    expect(emptySummary.numberQuestions.single.maximum, isNull);

    final missingAnswerSummary = service.calculate(
      records: [
        FormRecord(
          id: 'empty',
          templateId: 'patient-intake',
          templateVersion: 1,
          answers: const {},
          createdAt: DateTime(2026, 11, 20),
          syncStatus: SyncStatus.pending,
        ),
      ],
      questionsByVersion: const {1: versionOneQuestions},
    );
    expect(missingAnswerSummary.totalRecords, 1);
    expect(
      missingAnswerSummary.checkboxQuestions.single.options.first.count,
      0,
    );
    expect(missingAnswerSummary.numberQuestions.single.average, isNull);
  });
}
