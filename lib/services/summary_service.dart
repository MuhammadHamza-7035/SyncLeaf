import '../models/form_question.dart';
import '../models/form_record.dart';

class SummaryService {
  const SummaryService();

  SummaryResult calculate({
    required List<FormRecord> records,
    required Map<int, List<FormQuestion>> questionsByVersion,
  }) {
    final versions = questionsByVersion.keys.toList()..sort();
    final definitionsById = <String, List<FormQuestion>>{};
    for (final version in versions) {
      for (final question in questionsByVersion[version] ?? const []) {
        definitionsById.putIfAbsent(question.id, () => []).add(question);
      }
    }

    final checkboxes = <CheckboxQuestionSummary>[];
    final numbers = <NumberQuestionSummary>[];
    for (final entry in definitionsById.entries) {
      final questionId = entry.key;
      final definitions = entry.value;
      final latestQuestion = definitions.last;

      final checkboxDefinitions = definitions
          .where((question) => question.type == QuestionType.checkboxes)
          .toList();
      if (checkboxDefinitions.isNotEmpty) {
        final options = <String>[];
        for (final question in checkboxDefinitions) {
          for (final option in question.options) {
            if (!options.contains(option)) options.add(option);
          }
        }
        final optionSummaries = options.map((option) {
          final count = records.where((record) {
            final versionQuestions = questionsByVersion[record.templateVersion];
            final versionQuestion = versionQuestions
                ?.where((question) => question.id == questionId)
                .firstOrNull;
            if (versionQuestion?.type != QuestionType.checkboxes) return false;
            final value = record.answers[questionId];
            if (value is Iterable) {
              return value.any((item) => item.toString() == option);
            }
            return value?.toString() == option;
          }).length;
          final percent = records.isEmpty
              ? 0
              : (count * 100 / records.length).round();
          return CheckboxOptionSummary(
            option: option,
            count: count,
            percent: percent,
          );
        }).toList();
        checkboxes.add(
          CheckboxQuestionSummary(
            questionId: questionId,
            label: latestQuestion.label,
            options: optionSummaries,
          ),
        );
      }

      final numberVersions = definitions
          .where((question) => question.type == QuestionType.number)
          .map((question) => question.id)
          .toSet();
      if (numberVersions.isNotEmpty) {
        final values = <num>[];
        for (final record in records) {
          final versionQuestion = questionsByVersion[record.templateVersion]
              ?.where((question) => question.id == questionId)
              .firstOrNull;
          if (versionQuestion?.type != QuestionType.number) continue;
          final value = record.answers[questionId];
          if (value is num) {
            values.add(value);
          } else if (value != null) {
            final parsed = num.tryParse(value.toString());
            if (parsed != null) values.add(parsed);
          }
        }
        if (values.isEmpty) {
          numbers.add(
            NumberQuestionSummary(
              questionId: questionId,
              label: latestQuestion.label,
            ),
          );
        } else {
          final total = values.fold<num>(0, (sum, value) => sum + value);
          numbers.add(
            NumberQuestionSummary(
              questionId: questionId,
              label: latestQuestion.label,
              average: (total / values.length).round(),
              minimum: values.reduce((a, b) => a < b ? a : b),
              maximum: values.reduce((a, b) => a > b ? a : b),
            ),
          );
        }
      }
    }

    return SummaryResult(
      totalRecords: records.length,
      checkboxQuestions: checkboxes,
      numberQuestions: numbers,
    );
  }
}

class SummaryResult {
  const SummaryResult({
    required this.totalRecords,
    required this.checkboxQuestions,
    required this.numberQuestions,
  });

  final int totalRecords;
  final List<CheckboxQuestionSummary> checkboxQuestions;
  final List<NumberQuestionSummary> numberQuestions;
}

class CheckboxQuestionSummary {
  const CheckboxQuestionSummary({
    required this.questionId,
    required this.label,
    required this.options,
  });

  final String questionId;
  final String label;
  final List<CheckboxOptionSummary> options;
}

class CheckboxOptionSummary {
  const CheckboxOptionSummary({
    required this.option,
    required this.count,
    required this.percent,
  });

  final String option;
  final int count;
  final int percent;
}

class NumberQuestionSummary {
  const NumberQuestionSummary({
    required this.questionId,
    required this.label,
    this.average,
    this.minimum,
    this.maximum,
  });

  final String questionId;
  final String label;
  final int? average;
  final num? minimum;
  final num? maximum;
}
