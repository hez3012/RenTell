enum RoomConditionStatus {
  draft,
  awaitingAcknowledgment,
  acknowledged,
  unacknowledgedClosed,
}

extension RoomConditionStatusLabel on RoomConditionStatus {
  String get label => switch (this) {
    RoomConditionStatus.draft => 'Draft',
    RoomConditionStatus.awaitingAcknowledgment => 'Awaiting Acknowledgment',
    RoomConditionStatus.acknowledged => 'Acknowledged',
    RoomConditionStatus.unacknowledgedClosed => 'Unacknowledged (Closed)',
  };
}

class RoomConditionRecord {
  const RoomConditionRecord({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.roomLabel,
    required this.status,
    required this.itemCount,
    this.publishedAt,
    this.acknowledgedAt,
  });

  final String id;
  final String groupId;
  final String groupName;
  final String roomLabel;
  final RoomConditionStatus status;
  final int itemCount;
  final DateTime? publishedAt;
  final DateTime? acknowledgedAt;
}
