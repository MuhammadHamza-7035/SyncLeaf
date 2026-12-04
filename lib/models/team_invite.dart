class TeamInvite {
  const TeamInvite({
    required this.ownerUid,
    required this.templateId,
    required this.code,
    required this.createdAt,
    this.expiresAt,
  });

  final String ownerUid;
  final String templateId;
  final String code;
  final DateTime? expiresAt;
  final DateTime createdAt;
}
