enum IncidentCategory {
  damage,
  missingItem,
  maintenance,
  safetySecurity,
  cleanliness,
  other,
}

extension IncidentCategoryLabel on IncidentCategory {
  String get label => switch (this) {
    IncidentCategory.damage => 'Damage to Property',
    IncidentCategory.missingItem => 'Missing Item',
    IncidentCategory.maintenance => 'Maintenance / Repair',
    IncidentCategory.safetySecurity => 'Safety / Security',
    IncidentCategory.cleanliness => 'Cleanliness / Sanitation',
    IncidentCategory.other => 'Other',
  };
}

enum IncidentStatus { submitted, underReview, inProgress, resolved }

extension IncidentStatusLabel on IncidentStatus {
  String get label => switch (this) {
    IncidentStatus.submitted => 'Submitted',
    IncidentStatus.underReview => 'Under Review',
    IncidentStatus.inProgress => 'In Progress',
    IncidentStatus.resolved => 'Resolved',
  };

  /// Forward-only lifecycle order (D-100).
  int get order => switch (this) {
    IncidentStatus.submitted => 0,
    IncidentStatus.underReview => 1,
    IncidentStatus.inProgress => 2,
    IncidentStatus.resolved => 3,
  };
}

class IncidentReport {
  const IncidentReport({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.roomLabel,
    required this.category,
    required this.status,
    required this.description,
    required this.reportedBy,
    required this.reportedAt,
    this.locationArea,
    this.otherCategoryDetails,
    this.resolutionDetails,
  });

  final String id;
  final String groupId;
  final String groupName;
  final String roomLabel;
  final IncidentCategory category;
  final IncidentStatus status;
  final String description;
  final String reportedBy;
  final DateTime reportedAt;
  final String? locationArea;
  final String? otherCategoryDetails;
  final String? resolutionDetails;

  String get categoryDisplay => otherCategoryDetails == null
      ? category.label
      : '${category.label} — $otherCategoryDetails';

  IncidentReport copyWith({IncidentStatus? status, String? resolutionDetails}) {
    return IncidentReport(
      id: id,
      groupId: groupId,
      groupName: groupName,
      roomLabel: roomLabel,
      category: category,
      status: status ?? this.status,
      description: description,
      reportedBy: reportedBy,
      reportedAt: reportedAt,
      locationArea: locationArea,
      otherCategoryDetails: otherCategoryDetails,
      resolutionDetails: resolutionDetails ?? this.resolutionDetails,
    );
  }
}

class IncidentHistoryEntry {
  const IncidentHistoryEntry({
    required this.id,
    required this.incidentId,
    required this.toStatus,
    required this.changedBy,
    required this.changedAt,
    this.fromStatus,
    this.note,
  });

  final String id;
  final String incidentId;
  final IncidentStatus? fromStatus;
  final IncidentStatus toStatus;
  final String changedBy;
  final DateTime changedAt;
  final String? note;
}
