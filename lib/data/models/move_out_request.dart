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

/// Approved reason choices for the optional move-out reason dropdown (D-035).
const List<String> moveOutReasonOptions = <String>[
  'Moving to Another Residence',
  'Work or School Relocation',
  'Financial Considerations',
  'Family or Personal Circumstances',
  'Change in Living Arrangements',
  'Room or Property Concerns',
  'Safety or Security Concerns',
  'No Longer Needs Accommodation',
  'Other',
];

class MoveOutRequest {
  const MoveOutRequest({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.roomLabel,
    required this.tenantName,
    required this.requestedDepartureAt,
    required this.status,
    this.tenantProfileId,
    this.reason,
    this.otherReason,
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
  final String? tenantProfileId;
  final DateTime requestedDepartureAt;
  final MoveOutStatus status;

  /// Selected label from [moveOutReasonOptions], including `'Other'`.
  final String? reason;

  /// Required only when [reason] is `'Other'`.
  final String? otherReason;
  final String? message;
  final String? decisionReason;
  final DateTime? currentApprovedDepartureAt;
  final DateTime? acknowledgedAt;

  DateTime get effectiveDepartureAt =>
      currentApprovedDepartureAt ?? requestedDepartureAt;

  bool get isOutstanding =>
      status == MoveOutStatus.pendingReview ||
      status == MoveOutStatus.approvedScheduled;

  bool get wasAdjusted =>
      currentApprovedDepartureAt != null &&
      currentApprovedDepartureAt != requestedDepartureAt;

  String? get reasonDisplay {
    if (reason == null) return null;
    if (reason == 'Other' && otherReason != null && otherReason!.isNotEmpty) {
      return 'Other — $otherReason';
    }
    return reason;
  }

  MoveOutRequest copyWith({
    MoveOutStatus? status,
    String? decisionReason,
    DateTime? currentApprovedDepartureAt,
    DateTime? acknowledgedAt,
  }) {
    return MoveOutRequest(
      id: id,
      groupId: groupId,
      groupName: groupName,
      roomLabel: roomLabel,
      tenantName: tenantName,
      tenantProfileId: tenantProfileId,
      requestedDepartureAt: requestedDepartureAt,
      status: status ?? this.status,
      reason: reason,
      otherReason: otherReason,
      message: message,
      decisionReason: decisionReason ?? this.decisionReason,
      currentApprovedDepartureAt:
          currentApprovedDepartureAt ?? this.currentApprovedDepartureAt,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
    );
  }
}

enum MoveOutEventType {
  submitted,
  approved,
  rejected,
  withdrawn,
  cancelled,
  rescheduled,
  expired,
  completed,
  acknowledged,
}

extension MoveOutEventTypeLabel on MoveOutEventType {
  String get label => switch (this) {
    MoveOutEventType.submitted => 'Request submitted',
    MoveOutEventType.approved => 'Approved',
    MoveOutEventType.rejected => 'Rejected',
    MoveOutEventType.withdrawn => 'Withdrawn by Tenant',
    MoveOutEventType.cancelled => 'Cancelled',
    MoveOutEventType.rescheduled => 'Rescheduled',
    MoveOutEventType.expired => 'Expired',
    MoveOutEventType.completed => 'Completed',
    MoveOutEventType.acknowledged => 'Schedule acknowledged',
  };
}

class MoveOutHistoryEntry {
  const MoveOutHistoryEntry({
    required this.id,
    required this.requestId,
    required this.eventType,
    required this.actorName,
    required this.actorRole,
    required this.createdAt,
    this.fromStatus,
    this.toStatus,
    this.note,
  });

  final String id;
  final String requestId;
  final MoveOutEventType eventType;
  final MoveOutStatus? fromStatus;
  final MoveOutStatus? toStatus;
  final String actorName;
  final String actorRole;
  final String? note;
  final DateTime createdAt;
}
