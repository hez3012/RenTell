enum TenantEnrollmentStatus { pending, rejected }

class TenantEnrollmentInfo {
  const TenantEnrollmentInfo({
    required this.propertyName,
    required this.roomLabel,
    required this.groupName,
    required this.status,
    this.message,
    this.rejectionReason,
  });

  final String propertyName;
  final String roomLabel;
  final String groupName;
  final TenantEnrollmentStatus status;
  final String? message;
  final String? rejectionReason;

  TenantEnrollmentInfo copyWith({
    TenantEnrollmentStatus? status,
    String? rejectionReason,
  }) {
    return TenantEnrollmentInfo(
      propertyName: propertyName,
      roomLabel: roomLabel,
      groupName: groupName,
      status: status ?? this.status,
      message: message,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }
}

class InvitationPreview {
  const InvitationPreview({
    required this.invitationId,
    required this.propertyName,
    required this.roomLabel,
    required this.groupName,
  });

  final String invitationId;
  final String propertyName;
  final String roomLabel;
  final String groupName;
}

/// Normalizes an invitation code: uppercase, remove spaces and dashes.
String normalizeInvitationCode(String input) {
  return input.toUpperCase().replaceAll(RegExp(r'[\s-]+'), '');
}
