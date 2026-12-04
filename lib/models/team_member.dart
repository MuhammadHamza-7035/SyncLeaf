class TeamMember {
  const TeamMember({
    required this.ownerUid,
    required this.templateId,
    required this.memberUid,
    required this.role,
    required this.updatedAt,
    this.displayName,
  });

  final String ownerUid;
  final String templateId;
  final String memberUid;
  final String? displayName;
  final String role;
  final DateTime updatedAt;
}
