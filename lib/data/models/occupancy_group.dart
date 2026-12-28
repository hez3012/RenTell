enum OccupancyStatus { setup, active, closed, cancelled }

extension OccupancyStatusLabel on OccupancyStatus {
  String get label => switch (this) {
    OccupancyStatus.setup => 'Setup (Pre-activation)',
    OccupancyStatus.active => 'Active',
    OccupancyStatus.closed => 'Closed',
    OccupancyStatus.cancelled => 'Setup cancelled',
  };
}

class OccupancyGroup {
  const OccupancyGroup({
    required this.id,
    required this.roomId,
    required this.roomLabel,
    required this.groupName,
    required this.status,
    required this.monthlyRentCentavos,
    required this.dueDay,
  });

  final String id;
  final String roomId;
  final String roomLabel;
  final String groupName;
  final OccupancyStatus status;
  final int monthlyRentCentavos;
  final int dueDay;

  OccupancyGroup copyWith({
    String? groupName,
    OccupancyStatus? status,
    int? monthlyRentCentavos,
    int? dueDay,
  }) {
    return OccupancyGroup(
      id: id,
      roomId: roomId,
      roomLabel: roomLabel,
      groupName: groupName ?? this.groupName,
      status: status ?? this.status,
      monthlyRentCentavos: monthlyRentCentavos ?? this.monthlyRentCentavos,
      dueDay: dueDay ?? this.dueDay,
    );
  }
}
