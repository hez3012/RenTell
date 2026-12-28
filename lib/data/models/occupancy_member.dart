enum MemberType { designated, additional }

extension MemberTypeLabel on MemberType {
  String get label => switch (this) {
    MemberType.designated => 'Designated Tenant',
    MemberType.additional => 'Additional Tenant',
  };
}

class OccupancyMember {
  const OccupancyMember({
    required this.id,
    required this.groupId,
    required this.displayName,
    required this.membershipType,
    required this.joinedAt,
    this.tenantProfileId,
    this.leftAt,
  });

  final String id;
  final String groupId;
  final String? tenantProfileId;
  final String displayName;
  final MemberType membershipType;
  final DateTime joinedAt;
  final DateTime? leftAt;

  bool get isActive => leftAt == null;

  OccupancyMember copyWith({DateTime? leftAt, MemberType? membershipType}) {
    return OccupancyMember(
      id: id,
      groupId: groupId,
      tenantProfileId: tenantProfileId,
      displayName: displayName,
      membershipType: membershipType ?? this.membershipType,
      joinedAt: joinedAt,
      leftAt: leftAt ?? this.leftAt,
    );
  }
}
