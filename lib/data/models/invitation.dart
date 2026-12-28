enum InvitationStatus { active, used, revoked, expired }

extension InvitationStatusLabel on InvitationStatus {
  String get label => switch (this) {
    InvitationStatus.active => 'Active',
    InvitationStatus.used => 'Used',
    InvitationStatus.revoked => 'Revoked',
    InvitationStatus.expired => 'Expired',
  };
}

class Invitation {
  const Invitation({
    required this.id,
    required this.groupId,
    required this.code,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.usedAt,
    this.usedByProfileId,
    this.usedByName,
    this.revokedAt,
  });

  final String id;
  final String groupId;
  final String code;
  final InvitationStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final DateTime? usedAt;
  final String? usedByProfileId;
  final String? usedByName;
  final DateTime? revokedAt;

  Invitation copyWith({
    InvitationStatus? status,
    DateTime? usedAt,
    String? usedByProfileId,
    String? usedByName,
    DateTime? revokedAt,
  }) {
    return Invitation(
      id: id,
      groupId: groupId,
      code: code,
      status: status ?? this.status,
      createdAt: createdAt,
      expiresAt: expiresAt,
      usedAt: usedAt ?? this.usedAt,
      usedByProfileId: usedByProfileId ?? this.usedByProfileId,
      usedByName: usedByName ?? this.usedByName,
      revokedAt: revokedAt ?? this.revokedAt,
    );
  }
}
