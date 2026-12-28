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

/// In-memory sample data for the frontend-first phase.
class MockDatabase {
  final String ownerId = 'owner-1';
  final String tenantId = 'tenant-1';
  final String tenantGroupId = 'g1';

  final UserProfile ownerProfile = UserProfile(
    id: 'owner-1',
    role: AppRole.owner,
    displayName: 'Nena Reyes',
    email: 'nena.reyes@gmail.com',
    contactNumber: '0917 555 0142',
    onboardingCompletedAt: DateTime(2026, 10, 1),
  );

  final UserProfile tenantProfile = UserProfile(
    id: 'tenant-1',
    role: AppRole.tenant,
    displayName: 'Mika Santos',
    email: 'mika.santos@gmail.com',
    contactNumber: '0918 555 0198',
    onboardingCompletedAt: DateTime(2026, 10, 2),
  );

  /// Additional Tenant demo account, used to demonstrate the move-out flow.
  final UserProfile additionalTenantProfile = UserProfile(
    id: 'tenant-2',
    role: AppRole.tenant,
    displayName: 'Jomar Santos',
    email: 'jomar.santos@gmail.com',
    contactNumber: '0917 555 0111',
    onboardingCompletedAt: DateTime(2026, 10, 2),
  );

  final List<Property> properties = <Property>[
    const Property(
      id: 'p1',
      ownerId: 'owner-1',
      name: 'Reyes Boarding House',
      address: '123 Gen. Santos Ave., Lower Bicutan, Taguig City',
      description: 'Main boarding house — three rooms.',
    ),
    const Property(
      id: 'p2',
      ownerId: 'owner-1',
      name: 'Reyes Apartment',
      address: '45 M.L. Quezon St., Taguig City',
      description: 'Two-door apartment units.',
    ),
  ];

  final List<Room> rooms = <Room>[
    const Room(
      id: 'r101',
      propertyId: 'p1',
      label: 'Room 101',
      description: 'Corner room with electric fan and shared CR access.',
      availability: RoomAvailability.occupied,
    ),
    const Room(
      id: 'r102',
      propertyId: 'p1',
      label: 'Room 102',
      description: 'Street-facing room.',
      availability: RoomAvailability.occupied,
    ),
    const Room(
      id: 'r204',
      propertyId: 'p1',
      label: 'Room 204',
      description: 'Top-floor room.',
      availability: RoomAvailability.reserved,
    ),
    const Room(
      id: 'rA',
      propertyId: 'p2',
      label: 'Unit A',
      description: 'Ground-floor unit.',
      availability: RoomAvailability.occupied,
    ),
    const Room(
      id: 'rB',
      propertyId: 'p2',
      label: 'Unit B',
      description: 'Ground-floor unit.',
      availability: RoomAvailability.vacant,
    ),
  ];

  final List<OccupancyGroup> groups = <OccupancyGroup>[
    const OccupancyGroup(
      id: 'g1',
      roomId: 'r101',
      roomLabel: 'Room 101',
      groupName: 'Santos Family',
      status: OccupancyStatus.active,
      monthlyRentCentavos: 300000,
      dueDay: 5,
    ),
    const OccupancyGroup(
      id: 'g2',
      roomId: 'r102',
      roomLabel: 'Room 102',
      groupName: 'Dela Cruz Household',
      status: OccupancyStatus.active,
      monthlyRentCentavos: 350000,
      dueDay: 10,
    ),
    const OccupancyGroup(
      id: 'g3',
      roomId: 'r204',
      roomLabel: 'Room 204',
      groupName: 'Lim Family',
      status: OccupancyStatus.setup,
      monthlyRentCentavos: 280000,
      dueDay: 5,
    ),
    const OccupancyGroup(
      id: 'g4',
      roomId: 'rA',
      roomLabel: 'Unit A',
      groupName: 'Bautista Family',
      status: OccupancyStatus.active,
      monthlyRentCentavos: 450000,
      dueDay: 15,
    ),
    const OccupancyGroup(
      id: 'g5',
      roomId: 'rB',
      roomLabel: 'Unit B',
      groupName: 'Cruz Family',
      status: OccupancyStatus.closed,
      monthlyRentCentavos: 320000,
      dueDay: 20,
    ),
  ];

  final List<BillingPeriod> periods = <BillingPeriod>[
    BillingPeriod(
      id: 'bp1',
      groupId: 'g1',
      groupName: 'Santos Family',
      propertyName: 'Reyes Boarding House',
      roomLabel: 'Room 101',
      periodLabel: 'December 2026',
      dueDate: DateTime(2027, 1, 5),
      amountDueCentavos: 300000,
      paidCentavos: 150000,
      status: PaymentStatus.partiallyPaid,
    ),
    BillingPeriod(
      id: 'bp2',
      groupId: 'g1',
      groupName: 'Santos Family',
      propertyName: 'Reyes Boarding House',
      roomLabel: 'Room 101',
      periodLabel: 'November 2026',
      dueDate: DateTime(2026, 12, 5),
      amountDueCentavos: 300000,
      paidCentavos: 300000,
      status: PaymentStatus.fullyPaid,
    ),
    BillingPeriod(
      id: 'bp3',
      groupId: 'g2',
      groupName: 'Dela Cruz Household',
      propertyName: 'Reyes Boarding House',
      roomLabel: 'Room 102',
      periodLabel: 'December 2026',
      dueDate: DateTime(2026, 12, 10),
      amountDueCentavos: 350000,
      paidCentavos: 0,
      status: PaymentStatus.overdue,
    ),
    BillingPeriod(
      id: 'bp4',
      groupId: 'g4',
      groupName: 'Bautista Family',
      propertyName: 'Reyes Apartment',
      roomLabel: 'Unit A',
      periodLabel: 'December 2026',
      dueDate: DateTime(2027, 1, 15),
      amountDueCentavos: 450000,
      paidCentavos: 0,
      status: PaymentStatus.unpaid,
    ),
    BillingPeriod(
      id: 'bp5',
      groupId: 'g4',
      groupName: 'Bautista Family',
      propertyName: 'Reyes Apartment',
      roomLabel: 'Unit A',
      periodLabel: 'November 2026',
      dueDate: DateTime(2026, 12, 15),
      amountDueCentavos: 450000,
      paidCentavos: 450000,
      status: PaymentStatus.fullyPaid,
    ),
    BillingPeriod(
      id: 'bp6',
      groupId: 'g5',
      groupName: 'Cruz Family',
      propertyName: 'Reyes Apartment',
      roomLabel: 'Unit B',
      periodLabel: 'October 2026',
      dueDate: DateTime(2026, 10, 20),
      amountDueCentavos: 320000,
      paidCentavos: 120000,
      status: PaymentStatus.overdue,
    ),
  ];

  final List<PaymentTransaction> transactions = <PaymentTransaction>[
    PaymentTransaction(
      id: 'tx1',
      billingPeriodId: 'bp1',
      amountCentavos: 150000,
      paymentReceivedAt: DateTime(2026, 12, 20, 10, 0),
      recordedAt: DateTime(2026, 12, 20, 10, 5),
    ),
    PaymentTransaction(
      id: 'tx2',
      billingPeriodId: 'bp2',
      amountCentavos: 300000,
      paymentReceivedAt: DateTime(2026, 12, 3, 9, 30),
      recordedAt: DateTime(2026, 12, 3, 9, 35),
    ),
    PaymentTransaction(
      id: 'tx3',
      billingPeriodId: 'bp5',
      amountCentavos: 450000,
      paymentReceivedAt: DateTime(2026, 12, 14, 15, 0),
      recordedAt: DateTime(2026, 12, 14, 15, 10),
    ),
    PaymentTransaction(
      id: 'tx4',
      billingPeriodId: 'bp6',
      amountCentavos: 120000,
      paymentReceivedAt: DateTime(2026, 10, 18, 11, 0),
      recordedAt: DateTime(2026, 10, 18, 11, 5),
    ),
  ];

  final List<IncidentHistoryEntry> incidentHistory = <IncidentHistoryEntry>[
    IncidentHistoryEntry(
      id: 'ih1',
      incidentId: 'inc1',
      toStatus: IncidentStatus.submitted,
      changedBy: 'Mika Santos',
      changedAt: DateTime(2026, 12, 18, 14, 20),
      note: 'Report submitted.',
    ),
    IncidentHistoryEntry(
      id: 'ih2',
      incidentId: 'inc1',
      fromStatus: IncidentStatus.submitted,
      toStatus: IncidentStatus.underReview,
      changedBy: 'Owner',
      changedAt: DateTime(2026, 12, 19, 9, 0),
      note: 'Owner will inspect the faucet.',
    ),
    IncidentHistoryEntry(
      id: 'ih3',
      incidentId: 'inc1',
      fromStatus: IncidentStatus.underReview,
      toStatus: IncidentStatus.inProgress,
      changedBy: 'Owner',
      changedAt: DateTime(2026, 12, 20, 10, 0),
      note: 'Plumber scheduled for Dec 22.',
    ),
    IncidentHistoryEntry(
      id: 'ih4',
      incidentId: 'inc2',
      toStatus: IncidentStatus.submitted,
      changedBy: 'Owner',
      changedAt: DateTime(2026, 12, 20, 9, 10),
      note: 'Report submitted.',
    ),
    IncidentHistoryEntry(
      id: 'ih5',
      incidentId: 'inc2',
      fromStatus: IncidentStatus.submitted,
      toStatus: IncidentStatus.underReview,
      changedBy: 'Owner',
      changedAt: DateTime(2026, 12, 21, 8, 30),
      note: 'Checking with the previous occupants.',
    ),
    IncidentHistoryEntry(
      id: 'ih6',
      incidentId: 'inc3',
      toStatus: IncidentStatus.submitted,
      changedBy: 'Mika Santos',
      changedAt: DateTime(2026, 12, 26, 18, 45),
      note: 'Report submitted.',
    ),
    IncidentHistoryEntry(
      id: 'ih7',
      incidentId: 'inc4',
      toStatus: IncidentStatus.submitted,
      changedBy: 'Owner',
      changedAt: DateTime(2026, 12, 22, 11, 0),
      note: 'Report submitted.',
    ),
  ];

  final List<IncidentReport> incidents = <IncidentReport>[
    IncidentReport(
      id: 'inc1',
      groupId: 'g1',
      groupName: 'Santos Family',
      roomLabel: 'Room 101',
      category: IncidentCategory.maintenance,
      status: IncidentStatus.inProgress,
      description: 'Leaking faucet in the comfort room.',
      locationArea: 'Comfort room',
      reportedBy: 'Mika Santos',
      reportedAt: DateTime(2026, 12, 18, 14, 20),
    ),
    IncidentReport(
      id: 'inc2',
      groupId: 'g1',
      groupName: 'Santos Family',
      roomLabel: 'Room 101',
      category: IncidentCategory.missingItem,
      status: IncidentStatus.underReview,
      description: 'Electric fan is missing from the room.',
      locationArea: 'Room 101',
      reportedBy: 'Owner',
      reportedAt: DateTime(2026, 12, 20, 9, 10),
    ),
    IncidentReport(
      id: 'inc3',
      groupId: 'g1',
      groupName: 'Santos Family',
      roomLabel: 'Room 101',
      category: IncidentCategory.safetySecurity,
      status: IncidentStatus.submitted,
      description: 'Loose window lock in the bedroom.',
      locationArea: 'Bedroom window',
      reportedBy: 'Mika Santos',
      reportedAt: DateTime(2026, 12, 26, 18, 45),
    ),
    IncidentReport(
      id: 'inc4',
      groupId: 'g2',
      groupName: 'Dela Cruz Household',
      roomLabel: 'Room 102',
      category: IncidentCategory.damage,
      status: IncidentStatus.submitted,
      description: 'Small hole in the screen door.',
      locationArea: 'Main door',
      reportedBy: 'Owner',
      reportedAt: DateTime(2026, 12, 22, 11, 0),
    ),
  ];

  final List<MoveOutRequest> moveOutRequests = <MoveOutRequest>[
    MoveOutRequest(
      id: 'mor1',
      groupId: 'g1',
      groupName: 'Santos Family',
      roomLabel: 'Room 101',
      tenantName: 'Jomar Santos',
      tenantProfileId: 'tenant-2',
      requestedDepartureAt: DateTime(2026, 12, 30, 17, 0),
      status: MoveOutStatus.pendingReview,
      reason: 'Work or School Relocation',
      message: 'My new work assignment starts next month.',
    ),
    MoveOutRequest(
      id: 'mor2',
      groupId: 'g2',
      groupName: 'Dela Cruz Household',
      roomLabel: 'Room 102',
      tenantName: 'Ana Dela Cruz',
      requestedDepartureAt: DateTime(2027, 1, 5, 12, 0),
      status: MoveOutStatus.approvedScheduled,
      reason: 'Moving to Another Residence',
      currentApprovedDepartureAt: DateTime(2027, 1, 5, 12, 0),
    ),
  ];

  final List<MoveOutHistoryEntry> moveOutHistory = <MoveOutHistoryEntry>[
    MoveOutHistoryEntry(
      id: 'mh1',
      requestId: 'mor1',
      eventType: MoveOutEventType.submitted,
      toStatus: MoveOutStatus.pendingReview,
      actorName: 'Jomar Santos',
      actorRole: 'Additional Tenant',
      note: 'Request submitted.',
      createdAt: DateTime(2026, 12, 27, 9, 30),
    ),
    MoveOutHistoryEntry(
      id: 'mh2',
      requestId: 'mor2',
      eventType: MoveOutEventType.submitted,
      toStatus: MoveOutStatus.pendingReview,
      actorName: 'Ana Dela Cruz',
      actorRole: 'Additional Tenant',
      note: 'Request submitted.',
      createdAt: DateTime(2026, 12, 26, 10, 0),
    ),
    MoveOutHistoryEntry(
      id: 'mh3',
      requestId: 'mor2',
      eventType: MoveOutEventType.approved,
      fromStatus: MoveOutStatus.pendingReview,
      toStatus: MoveOutStatus.approvedScheduled,
      actorName: 'Nena Reyes',
      actorRole: 'Owner',
      note: 'Approved the requested departure schedule.',
      createdAt: DateTime(2026, 12, 27, 11, 15),
    ),
  ];

  final List<RoomConditionRecord> conditionRecords = <RoomConditionRecord>[
    RoomConditionRecord(
      id: 'rc1',
      groupId: 'g1',
      groupName: 'Santos Family',
      roomLabel: 'Room 101',
      status: RoomConditionStatus.awaitingAcknowledgment,
      itemCount: 8,
      publishedAt: DateTime(2026, 12, 15, 10, 0),
      generalNotes: 'Move-in inspection for Santos Family.',
    ),
    RoomConditionRecord(
      id: 'rc2',
      groupId: 'g2',
      groupName: 'Dela Cruz Household',
      roomLabel: 'Room 102',
      status: RoomConditionStatus.acknowledged,
      itemCount: 4,
      publishedAt: DateTime(2026, 12, 1, 10, 0),
      acknowledgedAt: DateTime(2026, 12, 2, 9, 15),
      generalNotes: 'Move-in inspection for Dela Cruz Household.',
      tenantNote: 'All items match what we saw at move-in.',
    ),
  ];

  final List<RoomConditionItem> conditionItems = <RoomConditionItem>[
    RoomConditionItem(
      id: 'rci1',
      recordId: 'rc1',
      itemName: 'Electric fan',
      condition: RoomItemCondition.good,
    ),
    RoomConditionItem(
      id: 'rci2',
      recordId: 'rc1',
      itemName: 'Wooden chair',
      condition: RoomItemCondition.fair,
      notes: 'Minor scratch on the seat.',
    ),
    RoomConditionItem(
      id: 'rci3',
      recordId: 'rc1',
      itemName: 'Study table',
      condition: RoomItemCondition.good,
    ),
    RoomConditionItem(
      id: 'rci4',
      recordId: 'rc1',
      itemName: 'CR door',
      condition: RoomItemCondition.good,
    ),
    RoomConditionItem(
      id: 'rci5',
      recordId: 'rc1',
      itemName: 'Shower head',
      condition: RoomItemCondition.good,
    ),
    RoomConditionItem(
      id: 'rci6',
      recordId: 'rc1',
      itemName: 'Window lock',
      condition: RoomItemCondition.fair,
      notes: 'A bit loose, still locks.',
    ),
    RoomConditionItem(
      id: 'rci7',
      recordId: 'rc1',
      itemName: 'Wall (left side)',
      condition: RoomItemCondition.good,
    ),
    RoomConditionItem(
      id: 'rci8',
      recordId: 'rc1',
      itemName: 'Mattress',
      condition: RoomItemCondition.good,
    ),
    RoomConditionItem(
      id: 'rci9',
      recordId: 'rc2',
      itemName: 'Electric fan',
      condition: RoomItemCondition.good,
    ),
    RoomConditionItem(
      id: 'rci10',
      recordId: 'rc2',
      itemName: 'Cabinet',
      condition: RoomItemCondition.good,
    ),
    RoomConditionItem(
      id: 'rci11',
      recordId: 'rc2',
      itemName: 'CR door',
      condition: RoomItemCondition.fair,
    ),
    RoomConditionItem(
      id: 'rci12',
      recordId: 'rc2',
      itemName: 'Window grills',
      condition: RoomItemCondition.good,
    ),
  ];

  final List<AppNotification> ownerNotifications = <AppNotification>[
    AppNotification(
      id: 'n1',
      title: 'New move-out request',
      body: 'Jomar Santos requested to move out of Room 101 on Dec 30, 5:00 PM PHT.',
      type: AppNotificationType.moveOut,
      createdAt: DateTime(2026, 12, 28, 8, 15),
    ),
    AppNotification(
      id: 'n2',
      title: 'Payment recorded',
      body: '₱1,500.00 partial payment recorded for Santos Family (December 2026).',
      type: AppNotificationType.payment,
      createdAt: DateTime(2026, 12, 27, 16, 40),
    ),
    AppNotification(
      id: 'n3',
      title: 'Incident reported',
      body: 'Mika Santos reported a loose window lock in Room 101.',
      type: AppNotificationType.incident,
      createdAt: DateTime(2026, 12, 26, 18, 46),
      isRead: true,
    ),
  ];

  final List<AppNotification> tenantNotifications = <AppNotification>[
    AppNotification(
      id: 'tn1',
      title: 'Room condition ready for review',
      body: 'Acknowledge the initial room condition record for Room 101.',
      type: AppNotificationType.roomCondition,
      createdAt: DateTime(2026, 12, 15, 10, 5),
    ),
    AppNotification(
      id: 'tn2',
      title: 'Payment due soon',
      body: 'Your ₱1,500.00 balance for December 2026 is due on Jan 5, 2027.',
      type: AppNotificationType.payment,
      createdAt: DateTime(2026, 12, 27, 9, 0),
    ),
    AppNotification(
      id: 'tn3',
      title: 'Incident update',
      body: 'Leaking faucet in the comfort room is now In Progress.',
      type: AppNotificationType.incident,
      createdAt: DateTime(2026, 12, 19, 11, 0),
      isRead: true,
    ),
  ];

  final List<OccupancyMember> members = <OccupancyMember>[
    OccupancyMember(
      id: 'm1',
      groupId: 'g1',
      tenantProfileId: 'tenant-1',
      displayName: 'Mika Santos',
      membershipType: MemberType.designated,
      joinedAt: DateTime(2026, 10, 2),
    ),
    OccupancyMember(
      id: 'm1b',
      groupId: 'g1',
      tenantProfileId: 'tenant-2',
      displayName: 'Jomar Santos',
      membershipType: MemberType.additional,
      joinedAt: DateTime(2026, 10, 2),
    ),
    OccupancyMember(
      id: 'm2',
      groupId: 'g2',
      displayName: 'Ana Dela Cruz',
      membershipType: MemberType.designated,
      joinedAt: DateTime(2026, 9, 1),
    ),
    OccupancyMember(
      id: 'm4',
      groupId: 'g4',
      displayName: 'Lorna Bautista',
      membershipType: MemberType.designated,
      joinedAt: DateTime(2026, 8, 15),
    ),
  ];

  final List<Invitation> invitations = <Invitation>[
    Invitation(
      id: 'inv-demo',
      groupId: 'g1',
      code: 'K7M4P9QX',
      status: InvitationStatus.active,
      createdAt: DateTime(2026, 12, 20, 9, 0),
      expiresAt: DateTime(2035, 1, 1),
    ),
    Invitation(
      id: 'inv-lim',
      groupId: 'g3',
      code: 'H8N3T6W2',
      status: InvitationStatus.active,
      createdAt: DateTime(2026, 12, 21, 9, 0),
      expiresAt: DateTime(2035, 1, 1),
    ),
  ];

  final List<EnrollmentRequest> enrollmentRequests = <EnrollmentRequest>[];

  List<String> groupIdsForOwner(String ownerId) {
    final List<String> propertyIds = properties
        .where((Property p) => p.ownerId == ownerId)
        .map((Property p) => p.id)
        .toList();
    final List<String> roomIds = rooms
        .where((Room r) => propertyIds.contains(r.propertyId))
        .map((Room r) => r.id)
        .toList();
    return groups
        .where((OccupancyGroup g) => roomIds.contains(g.roomId))
        .map((OccupancyGroup g) => g.id)
        .toList();
  }
}
