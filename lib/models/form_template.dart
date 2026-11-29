import 'form_question.dart';

class FormTemplate {
  const FormTemplate({
    required this.id,
    required this.name,
    required this.version,
    required this.questions,
    this.questionCount,
    this.recordCount,
  });

  final String id;
  final String name;
  final int version;
  final List<FormQuestion> questions;
  final int? questionCount;
  final int? recordCount;
}
