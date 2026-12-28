import '../../models/app_notification.dart';
import '../../models/billing.dart';
import '../../models/enrollment_request.dart';
import '../../models/incident.dart';
import '../../models/invitation.dart';
import '../../models/move_out_request.dart';
import '../../models/occupancy_group.dart';
import '../../models/occupancy_member.dart';
import '../../models/property.dart';
import '../../models/room.dart';
import '../../models/room_condition.dart';
import '../../models/user_profile.dart';

Map<String, dynamic> mapOf(dynamic value) =>
    Map<String, dynamic>.from(value as Map);

List<Map<String, dynamic>> listOfMaps(dynamic value) =>
    (value as List<dynamic>).map(mapOf).toList();

Map<String, dynamic>? mapOrNull(dynamic value) =>
    value == null ? null : mapOf(value);

int intOf(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

String? stringOrNull(dynamic value) {
  if (value == null) return null;
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}

DateTime dateOf(dynamic value) {
  if (value is DateTime) {
    return value.isUtc ? value.toLocal() : value;
  }
  return DateTime.parse(value.toString()).toLocal();
}

DateTime? dateOrNull(dynamic value) => value == null ? null : dateOf(value);

AppRole appRoleFrom(String? value) =>
    value == 'tenant' ? AppRole.tenant : AppRole.owner;

UserProfile profileFromMap(Map<String, dynamic> m) {
  return UserProfile(
    id: m['id'] as String,
    role: appRoleFrom(m['role'] as String?),
    displayName: (m['display_name'] ?? '') as String,
    email: (m['email'] ?? '') as String,
    contactNumber: (m['contact_number'] ?? '') as String,
    photoPath: stringOrNull(m['photo_path']),
    onboardingStep: stringOrNull(m['onboarding_step']),
    onboardingCompletedAt: dateOrNull(m['onboarding_completed_at']),
  );
}

Property propertyFromMap(Map<String, dynamic> m) {
  return Property(
    id: m['id'] as String,
    ownerId: (m['owner_id'] ?? '') as String,
    name: (m['name'] ?? '') as String,
    address: (m['address'] ?? '') as String,
    description: stringOrNull(m['description']),
    status: m['status'] == 'archived'
        ? PropertyStatus.archived
        : PropertyStatus.active,
  );
}

Room roomFromMap(
  Map<String, dynamic> m, {
  RoomAvailability availability = RoomAvailability.vacant,
}) {
  return Room(
    id: m['id'] as String,
    propertyId: m['property_id'] as String,
    label: (m['label'] ?? '') as String,
    description: stringOrNull(m['description']),
    availability: availability,
    archived: m['archived_at'] != null,
  );
}

OccupancyStatus occupancyStatusFrom(String? value) {
  return switch (value) {
    'active' => OccupancyStatus.active,
    'closed' => OccupancyStatus.closed,
    'cancelled' => OccupancyStatus.cancelled,
    _ => OccupancyStatus.setup,
  };
}

OccupancyGroup occupancyGroupFromMap(Map<String, dynamic> m) {
  return OccupancyGroup(
    id: m['id'] as String,
    roomId: m['room_id'] as String,
    roomLabel: (m['room_label'] ?? 'Room') as String,
    groupName: (m['group_name'] ?? '') as String,
    status: occupancyStatusFrom(m['status'] as String?),
    monthlyRentCentavos: intOf(m['monthly_rent_centavos']),
    dueDay: intOf(m['due_day'], fallback: 1),
  );
}

OccupancyMember memberFromMap(Map<String, dynamic> m) {
  Map<String, dynamic>? profile;
  final dynamic embedded = m['profiles'];
  if (embedded is Map) profile = mapOf(embedded);
  if (embedded is List && embedded.isNotEmpty) profile = mapOf(embedded.first);
  return OccupancyMember(
    id: m['id'] as String,
    groupId: m['occupancy_group_id'] as String,
    tenantProfileId: stringOrNull(m['tenant_profile_id']),
    displayName:
        stringOrNull(profile?['display_name']) ??
        stringOrNull(m['display_name']) ??
        'Tenant',
    membershipType: m['membership_type'] == 'designated'
        ? MemberType.designated
        : MemberType.additional,
    joinedAt: dateOf(m['joined_at']),
    leftAt: dateOrNull(m['left_at']),
  );
}

Invitation invitationFromMap(Map<String, dynamic> m) {
  final String status = (m['status'] ?? 'active') as String;
  return Invitation(
    id: m['id'] as String,
    groupId: m['group_id'] as String,
    code: (m['code'] ?? '') as String,
    status: switch (status) {
      'used' => InvitationStatus.used,
      'revoked' => InvitationStatus.revoked,
      'expired' => InvitationStatus.expired,
      _ => InvitationStatus.active,
    },
    createdAt: dateOf(m['created_at']),
    expiresAt: dateOf(m['expires_at']),
    usedAt: dateOrNull(m['used_at']),
    usedByProfileId: stringOrNull(m['used_by_profile_id']),
    revokedAt: dateOrNull(m['revoked_at']),
  );
}

EnrollmentRequest enrollmentRequestFromMap(Map<String, dynamic> m) {
  final String status = (m['status'] ?? 'pending') as String;
  return EnrollmentRequest(
    id: m['id'] as String,
    invitationId: m['invitation_id'] as String,
    groupId: m['group_id'] as String,
    tenantProfileId: m['tenant_profile_id'] as String,
    tenantName: (m['tenant_name'] ?? 'Tenant') as String,
    tenantEmail: (m['tenant_email'] ?? '') as String,
    message: stringOrNull(m['message_to_owner']),
    status: switch (status) {
      'accepted' => EnrollmentRequestStatus.accepted,
      'rejected' => EnrollmentRequestStatus.rejected,
      'cancelled' => EnrollmentRequestStatus.cancelled,
      _ => EnrollmentRequestStatus.pending,
    },
    createdAt: dateOf(m['created_at']),
    reviewedAt: dateOrNull(m['reviewed_at']),
  );
}

const List<String> _monthNames = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String periodLabelFromKey(String key) {
  final String year = key.length >= 4 ? key.substring(0, 4) : '';
  final int month = key.length >= 7
      ? int.tryParse(key.substring(5, 7)) ?? 1
      : 1;
  return '${_monthNames[(month - 1).clamp(0, 11)]} $year';
}

PaymentStatus paymentStatusFrom(String? value) {
  return switch (value) {
    'fully_paid' => PaymentStatus.fullyPaid,
    'partially_paid' => PaymentStatus.partiallyPaid,
    'overdue' => PaymentStatus.overdue,
    _ => PaymentStatus.unpaid,
  };
}

BillingPeriod billingPeriodFromMap(Map<String, dynamic> m) {
  final String key = (m['period_key'] ?? '') as String;
  return BillingPeriod(
    id: m['id'] as String,
    groupId: m['group_id'] as String,
    groupName: (m['group_name'] ?? 'Occupancy group') as String,
    propertyName: (m['property_name'] ?? 'Property') as String,
    roomLabel: (m['room_label'] ?? 'Room') as String,
    periodLabel: periodLabelFromKey(key),
    dueDate: DateTime.parse((m['due_date'] ?? key).toString().split('T').first),
    amountDueCentavos: intOf(m['amount_due_centavos']),
    paidCentavos: intOf(m['paid_centavos']),
    status: paymentStatusFrom(m['status'] as String?),
  );
}

PaymentTransaction paymentTransactionFromMap(Map<String, dynamic> m) {
  return PaymentTransaction(
    id: m['id'] as String,
    billingPeriodId: m['billing_period_id'] as String,
    amountCentavos: intOf(m['amount_centavos']),
    paymentReceivedAt: dateOf(m['payment_received_at']),
    recordedAt: dateOf(m['recorded_at']),
    status: m['status'] == 'voided'
        ? PaymentTransactionStatus.voided
        : PaymentTransactionStatus.recorded,
    voidedAt: dateOrNull(m['voided_at']),
    voidReason: stringOrNull(m['void_reason']),
    correctsTransactionId: stringOrNull(m['corrects_transaction_id']),
  );
}

IncidentCategory incidentCategoryFrom(String? value) {
  return switch (value) {
    'damage' => IncidentCategory.damage,
    'missing_item' => IncidentCategory.missingItem,
    'maintenance' => IncidentCategory.maintenance,
    'safety_security' => IncidentCategory.safetySecurity,
    'cleanliness' => IncidentCategory.cleanliness,
    _ => IncidentCategory.other,
  };
}

String incidentCategoryCode(IncidentCategory category) {
  return switch (category) {
    IncidentCategory.damage => 'damage',
    IncidentCategory.missingItem => 'missing_item',
    IncidentCategory.maintenance => 'maintenance',
    IncidentCategory.safetySecurity => 'safety_security',
    IncidentCategory.cleanliness => 'cleanliness',
    IncidentCategory.other => 'other',
  };
}

IncidentStatus incidentStatusFrom(String? value) {
  return switch (value) {
    'under_review' => IncidentStatus.underReview,
    'in_progress' => IncidentStatus.inProgress,
    'resolved' => IncidentStatus.resolved,
    _ => IncidentStatus.submitted,
  };
}

String incidentStatusCode(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.submitted => 'submitted',
    IncidentStatus.underReview => 'under_review',
    IncidentStatus.inProgress => 'in_progress',
    IncidentStatus.resolved => 'resolved',
  };
}

IncidentReport incidentFromMap(Map<String, dynamic> m) {
  final dynamic rawReportedBy = m['reported_by_name'];
  final List<dynamic>? embedded = m['profiles'] is List
      ? m['profiles'] as List<dynamic>
      : null;
  final String reportedBy =
      stringOrNull(rawReportedBy) ??
      (embedded != null && embedded.isNotEmpty
          ? stringOrNull(mapOf(embedded.first)['display_name'])
          : null) ??
      (m['reported_by_role'] == 'owner' ? 'Owner' : 'Tenant');
  return IncidentReport(
    id: m['id'] as String,
    groupId: m['occupancy_group_id'] as String,
    groupName: (m['group_name'] ?? 'Occupancy group') as String,
    roomLabel: (m['room_label'] ?? 'Room') as String,
    category: incidentCategoryFrom(m['category'] as String?),
    status: incidentStatusFrom(m['status'] as String?),
    description: (m['description'] ?? '') as String,
    reportedBy: reportedBy,
    reportedAt: dateOf(m['created_at']),
    locationArea: stringOrNull(m['location_area']),
    otherCategoryDetails: stringOrNull(m['other_category_details']),
    resolutionDetails: stringOrNull(m['resolution_details']),
  );
}

IncidentHistoryEntry incidentHistoryFromMap(Map<String, dynamic> m) {
  return IncidentHistoryEntry(
    id: m['id'] as String,
    incidentId: m['incident_id'] as String,
    fromStatus: m['from_status'] == null
        ? null
        : incidentStatusFrom(m['from_status'] as String?),
    toStatus: incidentStatusFrom(m['to_status'] as String?),
    changedBy: (m['changed_by_name'] ?? 'System') as String,
    changedAt: dateOf(m['created_at']),
    note: stringOrNull(m['note']),
  );
}

RoomConditionStatus roomConditionStatusFrom(String? value) {
  return switch (value) {
    'awaiting_acknowledgment' => RoomConditionStatus.awaitingAcknowledgment,
    'acknowledged' => RoomConditionStatus.acknowledged,
    'unacknowledged_closed' => RoomConditionStatus.unacknowledgedClosed,
    _ => RoomConditionStatus.draft,
  };
}

RoomConditionRecord roomConditionRecordFromMap(Map<String, dynamic> m) {
  return RoomConditionRecord(
    id: m['id'] as String,
    groupId: m['occupancy_group_id'] as String,
    groupName: (m['group_name'] ?? 'Occupancy group') as String,
    roomLabel: (m['room_label'] ?? 'Room') as String,
    status: roomConditionStatusFrom(m['status'] as String?),
    itemCount: intOf(m['item_count'] ?? m['itemCount']),
    publishedAt: dateOrNull(m['published_at']),
    acknowledgedAt: dateOrNull(m['acknowledged_at']),
    generalNotes: stringOrNull(m['general_notes']),
    tenantNote: stringOrNull(m['tenant_note']),
  );
}

RoomConditionItem roomConditionItemFromMap(Map<String, dynamic> m) {
  return RoomConditionItem(
    id: m['id'] as String,
    recordId: m['record_id'] as String,
    itemName: (m['item_name'] ?? '') as String,
    condition: switch (m['condition']) {
      'fair' => RoomItemCondition.fair,
      'damaged' => RoomItemCondition.damaged,
      'missing' => RoomItemCondition.missing,
      _ => RoomItemCondition.good,
    },
    notes: stringOrNull(m['notes']),
  );
}

MoveOutStatus moveOutStatusFrom(String? value) {
  return switch (value) {
    'approved_scheduled' => MoveOutStatus.approvedScheduled,
    'completed' => MoveOutStatus.completed,
    'rejected' => MoveOutStatus.rejected,
    'withdrawn' => MoveOutStatus.withdrawn,
    'cancelled' => MoveOutStatus.cancelled,
    'expired' => MoveOutStatus.expired,
    _ => MoveOutStatus.pendingReview,
  };
}

String moveOutReasonLabelFromCode(String? code) {
  return switch (code) {
    'moving_to_another_residence' => 'Moving to Another Residence',
    'work_or_school_relocation' => 'Work or School Relocation',
    'financial_considerations' => 'Financial Considerations',
    'family_or_personal_circumstances' => 'Family or Personal Circumstances',
    'change_in_living_arrangements' => 'Change in Living Arrangements',
    'room_or_property_concerns' => 'Room or Property Concerns',
    'safety_or_security_concerns' => 'Safety or Security Concerns',
    'no_longer_needs_accommodation' => 'No Longer Needs Accommodation',
    'other' => 'Other',
    _ => code ?? '',
  };
}

String? moveOutReasonCodeFromLabel(String? label) {
  return switch (label) {
    'Moving to Another Residence' => 'moving_to_another_residence',
    'Work or School Relocation' => 'work_or_school_relocation',
    'Financial Considerations' => 'financial_considerations',
    'Family or Personal Circumstances' => 'family_or_personal_circumstances',
    'Change in Living Arrangements' => 'change_in_living_arrangements',
    'Room or Property Concerns' => 'room_or_property_concerns',
    'Safety or Security Concerns' => 'safety_or_security_concerns',
    'No Longer Needs Accommodation' => 'no_longer_needs_accommodation',
    'Other' => 'other',
    _ => null,
  };
}

MoveOutRequest moveOutRequestFromMap(Map<String, dynamic> m) {
  final String? reasonCode = stringOrNull(m['reason_option']);
  return MoveOutRequest(
    id: m['id'] as String,
    groupId: m['occupancy_group_id'] as String,
    groupName: (m['group_name'] ?? 'Occupancy group') as String,
    roomLabel: (m['room_label'] ?? 'Room') as String,
    tenantName: (m['tenant_name'] ?? 'Tenant') as String,
    tenantProfileId: stringOrNull(m['tenant_profile_id']),
    requestedDepartureAt: dateOf(m['requested_departure_at']),
    status: moveOutStatusFrom(m['status'] as String?),
    reason: reasonCode == null ? null : moveOutReasonLabelFromCode(reasonCode),
    otherReason: stringOrNull(m['other_reason']),
    message: stringOrNull(m['message_to_owner']),
    decisionReason: stringOrNull(m['decision_reason']),
    currentApprovedDepartureAt: dateOrNull(m['current_approved_departure_at']),
    acknowledgedAt: dateOrNull(m['acknowledged_at']),
  );
}

MoveOutHistoryEntry moveOutHistoryFromMap(Map<String, dynamic> m) {
  final String event = (m['event_type'] ?? 'submitted') as String;
  return MoveOutHistoryEntry(
    id: m['id'] as String,
    requestId: m['request_id'] as String,
    eventType: switch (event) {
      'approved' => MoveOutEventType.approved,
      'rejected' => MoveOutEventType.rejected,
      'withdrawn' => MoveOutEventType.withdrawn,
      'cancelled' => MoveOutEventType.cancelled,
      'rescheduled' => MoveOutEventType.rescheduled,
      'expired' => MoveOutEventType.expired,
      'completed' => MoveOutEventType.completed,
      'acknowledged' => MoveOutEventType.acknowledged,
      _ => MoveOutEventType.submitted,
    },
    fromStatus: m['from_status'] == null
        ? null
        : moveOutStatusFrom(m['from_status'] as String?),
    toStatus: m['to_status'] == null
        ? null
        : moveOutStatusFrom(m['to_status'] as String?),
    actorName: (m['actor_name'] ?? 'System') as String,
    actorRole: switch (m['actor_role']) {
      'owner' => 'Owner',
      'tenant' => 'Tenant',
      'system' => 'System',
      _ => (m['actor_role'] ?? '').toString(),
    },
    note: stringOrNull(m['note']),
    createdAt: dateOf(m['created_at']),
  );
}

AppNotification notificationFromMap(Map<String, dynamic> m) {
  final String rawType = (m['type'] ?? '').toString().toLowerCase();
  final AppNotificationType type = switch (rawType) {
    'payment' => AppNotificationType.payment,
    'moveout' || 'move_out' => AppNotificationType.moveOut,
    'incident' => AppNotificationType.incident,
    'roomcondition' || 'room_condition' => AppNotificationType.roomCondition,
    'enrollment' => AppNotificationType.enrollment,
    _ => AppNotificationType.system,
  };
  return AppNotification(
    id: m['id'] as String,
    title: (m['title'] ?? '') as String,
    body: (m['body'] ?? '') as String,
    type: type,
    createdAt: dateOf(m['created_at']),
    isRead: m['read_at'] != null,
  );
}
