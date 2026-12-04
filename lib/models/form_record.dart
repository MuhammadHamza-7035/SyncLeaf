enum SyncStatus { pending, synced, failed }

class FormRecord {
  const FormRecord({
    required this.id,
    required this.templateId,
    required this.templateVersion,
    required this.answers,
    required this.createdAt,
    required this.syncStatus,
    this.authorUid,
    this.authorName,
    this.isShared = false,
  });

  final String id;
  final String templateId;
  final int templateVersion;
  final Map<String, Object?> answers;
  final DateTime createdAt;
  final SyncStatus syncStatus;
  final String? authorUid;
  final String? authorName;
  final bool isShared;
}
