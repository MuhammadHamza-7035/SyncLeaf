import '../models/form_question.dart';

abstract final class QuestionValidator {
  static const int minimumSingleChoiceOptions = 2;

  /// Returns the first problem with a single-choice question's options,
  /// or null when the question is valid or is another field type.
  static String? singleChoice(FormQuestion question) {
    if (question.type != QuestionType.singleChoice) return null;
    final options = question.options.map((option) => option.trim()).toList();
    if (options.length < minimumSingleChoiceOptions) {
      return 'Add at least $minimumSingleChoiceOptions options for '
          '"${question.label}".';
    }
    if (options.any((option) => option.isEmpty)) {
      return 'Fill in every option for "${question.label}".';
    }
    if (options.toSet().length != options.length) {
      return 'Options for "${question.label}" must be unique.';
    }
    return null;
  }

  /// Returns the first single-choice option problem across [questions].
  static String? singleChoiceQuestions(List<FormQuestion> questions) {
    for (final question in questions) {
      final error = singleChoice(question);
      if (error != null) return error;
    }
    return null;
  }
}
