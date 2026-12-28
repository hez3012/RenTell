enum MoveOutStatus {
  pendingReview,
  approvedScheduled,
  completed,
  rejected,
  withdrawn,
  cancelled,
  expired,
}

extension MoveOutStatusLabel on MoveOutStatus {
  String get label => switch (this) {
    MoveOutStatus.pendingReview => 'Pending Review',
    MoveOutStatus.approvedScheduled => 'Approved – Scheduled',
    MoveOutStatus.completed => 'Completed',
    MoveOutStatus.rejected => 'Rejected',
    MoveOutStatus.withdrawn => 'Withdrawn',
    MoveOutStatus.cancelled => 'Cancelled',
    MoveOutStatus.expired => 'Expired',
  };
}

class MoveOutRequest {
  const MoveOutRequest({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.roomLabel,
    required this.tenantName,
    required this.requestedDepartureAt,
    required this.status,
    this.reason,
    this.message,
    this.decisionReason,
    this.currentApprovedDepartureAt,
    this.acknowledgedAt,
  });

  final String id;
  final String groupId;
  final String groupName;
  final String roomLabel;
  final String tenantName;
  final DateTime requestedDepartureAt;
  final MoveOutStatus status;
  final String? reason;
  final String? message;
  final String? decisionReason;
  final DateTime? currentApprovedDepartureAt;
  final DateTime? acknowledgedAt;

  DateTime get effectiveDepartureAt =>
      currentApprovedDepartureAt ?? requestedDepartureAt;

  MoveOutRequest copyWith({
    MoveOutStatus? status,
    String? decisionReason,
    DateTime? currentApprovedDepartureAt,
  }) {
    return MoveOutRequest(
      id: id,
      groupId: groupId,
      groupName: groupName,
      roomLabel: roomLabel,
      tenantName: tenantName,
      requestedDepartureAt: requestedDepartureAt,
      status: status ?? this.status,
      reason: reason,
      message: message,
      decisionReason: decisionReason ?? this.decisionReason,
      currentApprovedDepartureAt:
          currentApprovedDepartureAt ?? this.currentApprovedDepartureAt,
      acknowledgedAt: acknowledgedAt,
    );
  }
}
