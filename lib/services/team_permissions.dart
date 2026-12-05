import '../models/form_record.dart';
import '../models/form_template.dart';

/// The team rules the UI follows. The repositories enforce the same rules for
/// every write, so hiding a button is never the only protection.
abstract final class TeamPermissions {
  static bool canEditTemplate(FormTemplate template) =>
      !template.isShared || template.shareRole == 'lead';

  static bool canEditRecord(
    FormRecord record,
    FormTemplate? template,
    String? activeUid,
  ) {
    if (template == null || !template.isShared) return true;
    final authorUid = record.authorUid;
    // A NULL author belongs to the local account from before team records
    // existed.
    return authorUid == null || authorUid == activeUid;
  }

  static bool canDeleteRecord(
    FormRecord record,
    FormTemplate? template,
    String? activeUid,
  ) {
    if (template == null || !template.isShared) return true;
    final authorUid = record.authorUid;
    return authorUid == null ||
        authorUid == activeUid ||
        template.shareRole == 'lead';
  }

  static String roleLabel(FormTemplate template) {
    if (!template.isShared) return 'Personal';
    return template.shareRole == 'lead' ? 'Lead' : 'Member';
  }
}
