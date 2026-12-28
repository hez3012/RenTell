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
  final String? resolutionDetails;
}
