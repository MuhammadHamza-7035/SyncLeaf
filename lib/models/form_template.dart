import 'form_question.dart';

class FormTemplate {
  const FormTemplate({
    required this.id,
    required this.name,
    required this.version,
    required this.questions,
    this.questionCount,
    this.recordCount,
    this.isShared = false,
    this.shareRole,
    this.sharedOwnerUid,
  });

  final String id;
  final String name;
  final int version;
  final List<FormQuestion> questions;
  final int? questionCount;
  final int? recordCount;
  final bool isShared;
  final String? shareRole;
  final String? sharedOwnerUid;
}
