enum QuestionType {
  shortText,
  longText,
  number,
  date,
  checkboxes,
  singleChoice,
}

class FormQuestion {
  const FormQuestion({
    required this.id,
    required this.label,
    required this.type,
    this.required = false,
    this.options = const [],
    this.min,
    this.max,
  });

  final String id;
  final String label;
  final QuestionType type;
  final bool required;
  final List<String> options;
  final num? min;
  final num? max;
}
