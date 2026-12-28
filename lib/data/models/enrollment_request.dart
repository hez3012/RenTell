enum EnrollmentRequestStatus { pending, accepted, rejected, cancelled }

extension EnrollmentRequestStatusLabel on EnrollmentRequestStatus {
  String get label => switch (this) {
    EnrollmentRequestStatus.pending => 'Pending Review',
    EnrollmentRequestStatus.accepted => 'Accepted',
    EnrollmentRequestStatus.rejected => 'Rejected',
    EnrollmentRequestStatus.cancelled => 'Cancelled',
  };
}

class EnrollmentRequest {
  const EnrollmentRequest({
    required this.id,
    required this.invitationId,
    required this.groupId,
    required this.tenantProfileId,
    required this.tenantName,
    required this.tenantEmail,
    required this.status,
    required this.createdAt,
    this.message,
    this.reviewedAt,
  });

  final String id;
  final String invitationId;
  final String groupId;
  final String tenantProfileId;
  final String tenantName;
  final String tenantEmail;
  final String? message;
  final EnrollmentRequestStatus status;
  final DateTime createdAt;
  final DateTime? reviewedAt;

  EnrollmentRequest copyWith({
    EnrollmentRequestStatus? status,
    DateTime? reviewedAt,
  }) {
    return EnrollmentRequest(
      id: id,
      invitationId: invitationId,
      groupId: groupId,
      tenantProfileId: tenantProfileId,
      tenantName: tenantName,
      tenantEmail: tenantEmail,
      message: message,
      status: status ?? this.status,
      createdAt: createdAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
    );
  }
}
