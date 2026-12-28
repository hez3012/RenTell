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
}
