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

enum RoomItemCondition { good, fair, damaged, missing }

extension RoomItemConditionLabel on RoomItemCondition {
  String get label => switch (this) {
    RoomItemCondition.good => 'Good',
    RoomItemCondition.fair => 'Fair (minor wear)',
    RoomItemCondition.damaged => 'Damaged',
    RoomItemCondition.missing => 'Missing',
  };
}

class RoomConditionItem {
  const RoomConditionItem({
    required this.id,
    required this.recordId,
    required this.itemName,
    required this.condition,
    this.notes,
  });

  final String id;
  final String recordId;
  final String itemName;
  final RoomItemCondition condition;
  final String? notes;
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
    this.generalNotes,
    this.tenantNote,
  });

  final String id;
  final String groupId;
  final String groupName;
  final String roomLabel;
  final RoomConditionStatus status;
  final int itemCount;
  final DateTime? publishedAt;
  final DateTime? acknowledgedAt;
  final String? generalNotes;
  final String? tenantNote;

  RoomConditionRecord copyWith({
    RoomConditionStatus? status,
    int? itemCount,
    DateTime? publishedAt,
    DateTime? acknowledgedAt,
    String? generalNotes,
    String? tenantNote,
  }) {
    return RoomConditionRecord(
      id: id,
      groupId: groupId,
      groupName: groupName,
      roomLabel: roomLabel,
      status: status ?? this.status,
      itemCount: itemCount ?? this.itemCount,
      publishedAt: publishedAt ?? this.publishedAt,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      generalNotes: generalNotes ?? this.generalNotes,
      tenantNote: tenantNote ?? this.tenantNote,
    );
  }
}
