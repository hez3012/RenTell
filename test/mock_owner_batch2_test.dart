import 'package:flutter_test/flutter_test.dart';
import 'package:rentell/app/state/app_session.dart';
import 'package:rentell/data/models/app_notification.dart';
import 'package:rentell/data/models/billing.dart';
import 'package:rentell/data/models/incident.dart';
import 'package:rentell/data/models/move_out_request.dart';
import 'package:rentell/data/models/occupancy_member.dart';
import 'package:rentell/data/models/room_condition.dart';
import 'package:rentell/data/models/user_profile.dart';
import 'package:rentell/data/repositories/auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_billing_repository.dart';
import 'package:rentell/data/repositories/mock/mock_database.dart';
import 'package:rentell/data/repositories/mock/mock_incident_repository.dart';
import 'package:rentell/data/repositories/mock/mock_notification_repository.dart';
import 'package:rentell/data/repositories/mock/mock_occupancy_repository.dart';
import 'package:rentell/data/repositories/mock/mock_room_condition_repository.dart';
import 'package:rentell/data/repositories/repository_exception.dart';

MoveOutRequest _pendingMoveOut(String id, {String groupId = 'g1'}) {
  return MoveOutRequest(
    id: id,
    groupId: groupId,
    groupName: groupId == 'g1' ? 'Santos Family' : 'Dela Cruz Household',
    roomLabel: groupId == 'g1' ? 'Room 101' : 'Room 102',
    tenantName: 'Jomar Santos',
    requestedDepartureAt: DateTime.now().add(const Duration(days: 7)),
    status: MoveOutStatus.pendingReview,
    reason: 'Work or School Relocation',
    message: 'Please approve my move-out.',
  );
}

void main() {
  group('Owner Batch 2 mock repositories', () {
    late MockDatabase db;

    setUp(() {
      db = MockDatabase();
    });

    test('payment record updates balance/status, blocks overpayment and duplicates', () async {
      final MockBillingRepository repo = MockBillingRepository(db);

      // Seeded bp1 is partially paid: ₱3,000 due, ₱1,500 paid.
      expect(
        () => repo.recordPayment(
          periodId: 'bp1',
          amountCentavos: 0,
          paymentReceivedAt: DateTime.now(),
          idempotencyKey: 'pay-zero',
        ),
        throwsA(isA<RepositoryException>()),
      );
      expect(
        () => repo.recordPayment(
          periodId: 'bp1',
          amountCentavos: 150001,
          paymentReceivedAt: DateTime.now(),
          idempotencyKey: 'pay-over',
        ),
        throwsA(isA<RepositoryException>()),
      );

      final BillingPeriod paidOff = await repo.recordPayment(
        periodId: 'bp1',
        amountCentavos: 150000,
        paymentReceivedAt: DateTime.now(),
        idempotencyKey: 'pay-1',
      );
      expect(paidOff.paidCentavos, 300000);
      expect(paidOff.balanceCentavos, 0);
      expect(paidOff.status, PaymentStatus.fullyPaid);

      final List<PaymentTransaction> transactions = await repo
          .getTransactionsForPeriod('bp1');
      expect(transactions, hasLength(2));
      expect(
        transactions.any((PaymentTransaction t) => t.id == 'pay-1'),
        isTrue,
      );

      // Already fully paid: no second payment can be recorded.
      expect(
        () => repo.recordPayment(
          periodId: 'bp1',
          amountCentavos: 100,
          paymentReceivedAt: DateTime.now(),
          idempotencyKey: 'pay-2',
        ),
        throwsA(isA<RepositoryException>()),
      );

      // Duplicate idempotency key is rejected without double-recording.
      await repo.recordPayment(
        periodId: 'bp3',
        amountCentavos: 100000,
        paymentReceivedAt: DateTime.now(),
        idempotencyKey: 'pay-dup',
      );
      expect(
        () => repo.recordPayment(
          periodId: 'bp3',
          amountCentavos: 100000,
          paymentReceivedAt: DateTime.now(),
          idempotencyKey: 'pay-dup',
        ),
        throwsA(isA<RepositoryException>()),
      );
      expect((await repo.getPeriodById('bp3'))!.paidCentavos, 100000);
      expect((await repo.getPeriodsForOwner('owner-1')).length, 6);
    });

    test('void payment requires reason, recalculates balance, and replacement links once', () async {
      final MockBillingRepository repo = MockBillingRepository(db);

      expect(
        () => repo.voidPayment(transactionId: 'tx1', reason: '   '),
        throwsA(isA<RepositoryException>()),
      );

      await repo.voidPayment(
        transactionId: 'tx1',
        reason: 'Recorded the wrong amount',
      );
      BillingPeriod afterVoid = (await repo.getPeriodById('bp1'))!;
      expect(afterVoid.paidCentavos, 0);
      expect(afterVoid.balanceCentavos, 300000);
      expect(afterVoid.status, isNot(PaymentStatus.fullyPaid));

      final List<PaymentTransaction> afterVoidTx = await repo
          .getTransactionsForPeriod('bp1');
      final PaymentTransaction voided = afterVoidTx.firstWhere(
        (PaymentTransaction t) => t.id == 'tx1',
      );
      expect(voided.status, PaymentTransactionStatus.voided);
      expect(voided.voidReason, 'Recorded the wrong amount');
      expect(voided.voidedAt, isNotNull);

      // Voiding the same transaction twice fails.
      expect(
        () => repo.voidPayment(transactionId: 'tx1', reason: 'Again'),
        throwsA(isA<RepositoryException>()),
      );

      // A replacement must point at a voided transaction on this period.
      expect(
        () => repo.recordPayment(
          periodId: 'bp1',
          amountCentavos: 150000,
          paymentReceivedAt: DateTime.now(),
          idempotencyKey: 'pay-bad-repl',
          correctsTransactionId: 'tx2',
        ),
        throwsA(isA<RepositoryException>()),
      );

      final BillingPeriod replaced = await repo.recordPayment(
        periodId: 'bp1',
        amountCentavos: 150000,
        paymentReceivedAt: DateTime.now(),
        idempotencyKey: 'pay-repl-1',
        correctsTransactionId: 'tx1',
      );
      expect(replaced.paidCentavos, 150000);
      expect(replaced.balanceCentavos, 150000);
      final List<PaymentTransaction> txs = await repo.getTransactionsForPeriod(
        'bp1',
      );
      final PaymentTransaction replacement = txs.firstWhere(
        (PaymentTransaction t) => t.id == 'pay-repl-1',
      );
      expect(replacement.isRecorded, isTrue);
      expect(replacement.correctsTransactionId, 'tx1');

      // A second recorded replacement for the same void is blocked.
      expect(
        () => repo.recordPayment(
          periodId: 'bp1',
          amountCentavos: 1000,
          paymentReceivedAt: DateTime.now(),
          idempotencyKey: 'pay-repl-2',
          correctsTransactionId: 'tx1',
        ),
        throwsA(isA<RepositoryException>()),
      );
    });

    test('closed-group receivables remain payable', () async {
      final MockBillingRepository repo = MockBillingRepository(db);
      final BillingPeriod before = (await repo.getPeriodById('bp6'))!;
      expect(before.balanceCentavos, 200000);

      final BillingPeriod settled = await repo.recordPayment(
        periodId: 'bp6',
        amountCentavos: 200000,
        paymentReceivedAt: DateTime.now(),
        idempotencyKey: 'pay-closed-1',
      );
      expect(settled.paidCentavos, 320000);
      expect(settled.balanceCentavos, 0);
      expect(settled.status, PaymentStatus.fullyPaid);
      expect(db.groups.firstWhere((g) => g.id == 'g5').status.name, 'closed');
    });

    test('incident creation validates active group, description, and Other details', () async {
      final MockIncidentRepository repo = MockIncidentRepository(db);

      expect(
        () => repo.createIncident(
          groupId: 'g3', // Setup group, not active.
          category: IncidentCategory.damage,
          description: 'Broken pane.',
          reportedByName: 'Nena Reyes',
        ),
        throwsA(isA<RepositoryException>()),
      );
      expect(
        () => repo.createIncident(
          groupId: 'g1',
          category: IncidentCategory.other,
          description: 'Something else.',
          reportedByName: 'Nena Reyes',
        ),
        throwsA(isA<RepositoryException>()),
      );
      expect(
        () => repo.createIncident(
          groupId: 'g1',
          category: IncidentCategory.cleanliness,
          description: '   ',
          reportedByName: 'Nena Reyes',
        ),
        throwsA(isA<RepositoryException>()),
      );

      final IncidentReport created = await repo.createIncident(
        groupId: 'g1',
        category: IncidentCategory.other,
        otherCategoryDetails: 'Pest infestation',
        locationArea: 'Kitchen',
        description: 'Ants near the sink.',
        reportedByName: 'Nena Reyes',
      );
      expect(created.status, IncidentStatus.submitted);
      expect(created.categoryDisplay, 'Other — Pest infestation');
      expect(created.locationArea, 'Kitchen');
      expect(created.reportedBy, 'Nena Reyes');
      expect(db.incidents, hasLength(5));

      final List<IncidentHistoryEntry> history = await repo
          .getHistoryForIncident(created.id);
      expect(history, hasLength(1));
      expect(history.first.fromStatus, isNull);
      expect(history.first.toStatus, IncidentStatus.submitted);
    });

    test('incident status moves forward only and Resolved requires resolution details', () async {
      final MockIncidentRepository repo = MockIncidentRepository(db);

      // inc3 starts as Submitted.
      expect(
        () => repo.updateIncidentStatus(
          incidentId: 'inc3',
          newStatus: IncidentStatus.submitted,
        ),
        throwsA(isA<RepositoryException>()),
      );
      final IncidentReport underReview = await repo.updateIncidentStatus(
        incidentId: 'inc3',
        newStatus: IncidentStatus.underReview,
        note: 'Checking the window lock.',
      );
      expect(underReview.status, IncidentStatus.underReview);

      // Backward transitions are rejected.
      expect(
        () => repo.updateIncidentStatus(
          incidentId: 'inc3',
          newStatus: IncidentStatus.submitted,
        ),
        throwsA(isA<RepositoryException>()),
      );

      // Resolved without resolution details is rejected and leaves status.
      expect(
        () => repo.updateIncidentStatus(
          incidentId: 'inc3',
          newStatus: IncidentStatus.resolved,
          resolutionDetails: '  ',
        ),
        throwsA(isA<RepositoryException>()),
      );
      expect(
        (await repo.getIncidentById('inc3'))!.status,
        IncidentStatus.underReview,
      );

      final IncidentReport resolved = await repo.updateIncidentStatus(
        incidentId: 'inc3',
        newStatus: IncidentStatus.resolved,
        resolutionDetails: 'Replaced the loose lock.',
      );
      expect(resolved.status, IncidentStatus.resolved);
      expect(resolved.resolutionDetails, 'Replaced the loose lock.');
      final List<IncidentHistoryEntry> history = await repo
          .getHistoryForIncident('inc3');
      expect(history, hasLength(3));
      expect(history.last.fromStatus, IncidentStatus.underReview);
      expect(history.last.toStatus, IncidentStatus.resolved);
      expect(history.last.note, 'Replaced the loose lock.');

      // Resolved is final.
      expect(
        () => repo.updateIncidentStatus(
          incidentId: 'inc3',
          newStatus: IncidentStatus.inProgress,
        ),
        throwsA(isA<RepositoryException>()),
      );
    });

    test('room condition draft -> publish -> edit awaiting, then lock when acknowledged', () async {
      final MockRoomConditionRepository repo = MockRoomConditionRepository(db);

      // Setup group g3 has no initial condition record yet.
      final RoomConditionRecord draft = await repo.saveRecord(
        groupId: 'g3',
        generalNotes: 'Move-in inspection for Lim Family.',
        items: const <RoomConditionItem>[],
      );
      expect(draft.status, RoomConditionStatus.draft);
      expect(draft.itemCount, 0);
      expect((await repo.getInitialRecordForGroup('g3'))!.id, draft.id);

      // Publishing an empty draft is blocked.
      expect(
        () => repo.publishRecord(draft.id),
        throwsA(isA<RepositoryException>()),
      );

      final RoomConditionRecord withItems = await repo.saveRecord(
        recordId: draft.id,
        groupId: 'g3',
        generalNotes: 'Move-in inspection for Lim Family.',
        items: const <RoomConditionItem>[
          RoomConditionItem(
            id: '',
            recordId: '',
            itemName: 'Electric fan',
            condition: RoomItemCondition.good,
          ),
          RoomConditionItem(
            id: '',
            recordId: '',
            itemName: 'CR door',
            condition: RoomItemCondition.fair,
            notes: 'Loose hinge.',
          ),
        ],
      );
      expect(withItems.itemCount, 2);
      final List<RoomConditionItem> savedItems = await repo.getItemsForRecord(
        draft.id,
      );
      expect(savedItems.map((i) => i.itemName), <String>[
        'Electric fan',
        'CR door',
      ]);
      expect(savedItems.last.notes, 'Loose hinge.');

      final RoomConditionRecord published = await repo.publishRecord(draft.id);
      expect(published.status, RoomConditionStatus.awaitingAcknowledgment);
      expect(published.publishedAt, isNotNull);
      expect(published.itemCount, 2);

      // Publishing again fails.
      expect(
        () => repo.publishRecord(draft.id),
        throwsA(isA<RepositoryException>()),
      );

      // Awaiting-acknowledgment records can still be edited.
      final RoomConditionRecord edited = await repo.saveRecord(
        recordId: draft.id,
        groupId: 'g3',
        generalNotes: 'Updated before acknowledgment.',
        items: const <RoomConditionItem>[
          RoomConditionItem(
            id: '',
            recordId: '',
            itemName: 'Electric fan',
            condition: RoomItemCondition.good,
          ),
        ],
      );
      expect(edited.itemCount, 1);
      expect(edited.generalNotes, 'Updated before acknowledgment.');
      expect(edited.status, RoomConditionStatus.awaitingAcknowledgment);

      // One initial record per group.
      expect(
        () =>
            repo.saveRecord(groupId: 'g3', items: const <RoomConditionItem>[]),
        throwsA(isA<RepositoryException>()),
      );

      // Acknowledged records are locked.
      expect(
        () => repo.saveRecord(
          recordId: 'rc2',
          groupId: 'g2',
          items: const <RoomConditionItem>[],
        ),
        throwsA(isA<RepositoryException>()),
      );
      expect((await repo.getRecordsForOwner('owner-1')).length, 3);
    });

    test('move-out approval schedules future departure and cancellation requires written reason', () async {
      final MockOccupancyRepository repo = MockOccupancyRepository(db);
      db.moveOutRequests.add(_pendingMoveOut('mor-test-approve'));

      expect(
        () => repo.reviewMoveOutRequest(
          'mor-test-approve',
          approve: true,
          approvedDepartureAt: DateTime.now().subtract(
            const Duration(minutes: 5),
          ),
        ),
        throwsA(isA<RepositoryException>()),
      );

      final MoveOutRequest approved = await repo.reviewMoveOutRequest(
        'mor-test-approve',
        approve: true,
      );
      expect(approved.status, MoveOutStatus.approvedScheduled);
      expect(
        approved.currentApprovedDepartureAt,
        approved.requestedDepartureAt,
      );
      expect(approved.effectiveDepartureAt, approved.requestedDepartureAt);

      // Cannot review an already-approved request again.
      expect(
        () => repo.reviewMoveOutRequest(
          'mor-test-approve',
          approve: false,
          rejectionReason: 'Too late',
        ),
        throwsA(isA<RepositoryException>()),
      );

      expect(
        () => repo.cancelApprovedMoveOut('mor-test-approve', reason: ' '),
        throwsA(isA<RepositoryException>()),
      );

      final MoveOutRequest cancelled = await repo.cancelApprovedMoveOut(
        'mor-test-approve',
        reason: 'Tenant changed plans.',
      );
      expect(cancelled.status, MoveOutStatus.cancelled);
      expect(cancelled.decisionReason, 'Tenant changed plans.');
      expect(
        cancelled.currentApprovedDepartureAt,
        approved.currentApprovedDepartureAt,
      );

      expect(
        () => repo.cancelApprovedMoveOut('mor-test-approve', reason: 'Again'),
        throwsA(isA<RepositoryException>()),
      );
    });

    test(
      'move-out rejection requires written reason and stays final',
      () async {
        final MockOccupancyRepository repo = MockOccupancyRepository(db);
        db.moveOutRequests.add(_pendingMoveOut('mor-test-reject'));

        expect(
          () => repo.reviewMoveOutRequest(
            'mor-test-reject',
            approve: false,
            rejectionReason: '   ',
          ),
          throwsA(isA<RepositoryException>()),
        );

        final MoveOutRequest rejected = await repo.reviewMoveOutRequest(
          'mor-test-reject',
          approve: false,
          rejectionReason: 'Lease is still active until March.',
        );
        expect(rejected.status, MoveOutStatus.rejected);
        expect(rejected.decisionReason, 'Lease is still active until March.');
        expect(rejected.currentApprovedDepartureAt, isNull);

        expect(
          () => repo.reviewMoveOutRequest('mor-test-reject', approve: true),
          throwsA(isA<RepositoryException>()),
        );
        expect(
          () => repo.cancelApprovedMoveOut(
            'mor-test-reject',
            reason: 'Not allowed',
          ),
          throwsA(isA<RepositoryException>()),
        );
      },
    );

    test('member management removes only active additional tenants and promotes replacement', () async {
      final MockOccupancyRepository repo = MockOccupancyRepository(db);

      // Designated Tenant cannot be removed directly.
      expect(
        () => repo.removeMember('m1'),
        throwsA(isA<RepositoryException>()),
      );

      // Active Additional Tenant can be removed (soft membership end).
      await repo.removeMember('m1b');
      OccupancyMember removed = db.members.firstWhere((m) => m.id == 'm1b');
      expect(removed.isActive, isFalse);
      expect(removed.leftAt, isNotNull);
      expect(
        () => repo.removeMember('m1b'),
        throwsA(isA<RepositoryException>()),
      );

      // Restore a fresh database scenario for replacement.
      db = MockDatabase();
      final MockOccupancyRepository freshRepo = MockOccupancyRepository(db);
      await freshRepo.replaceDesignatedTenant(
        groupId: 'g1',
        leavingMemberId: 'm1',
        newDesignatedMemberId: 'm1b',
      );
      final OccupancyMember leaving = db.members.firstWhere(
        (m) => m.id == 'm1',
      );
      final OccupancyMember promoted = db.members.firstWhere(
        (m) => m.id == 'm1b',
      );
      expect(leaving.isActive, isFalse);
      expect(leaving.leftAt, isNotNull);
      expect(leaving.membershipType, MemberType.designated);
      expect(promoted.isActive, isTrue);
      expect(promoted.membershipType, MemberType.designated);

      // Replacing with a non-additional/ inactive member is rejected.
      expect(
        () => freshRepo.replaceDesignatedTenant(
          groupId: 'g1',
          leavingMemberId: 'm1b',
          newDesignatedMemberId: 'm1',
        ),
        throwsA(isA<RepositoryException>()),
      );

      // Group g4 has no active Additional Tenant to promote.
      expect(
        () => freshRepo.replaceDesignatedTenant(
          groupId: 'g4',
          leavingMemberId: 'm4',
          newDesignatedMemberId: 'm1b',
        ),
        throwsA(isA<RepositoryException>()),
      );
    });

    test('notification mark-read persists per profile and profile update syncs session', () async {
      final MockAuthRepository authRepo = MockAuthRepository(db);
      final MockNotificationRepository notificationRepo =
          MockNotificationRepository(db);
      final AppSession session = AppSession(authRepository: authRepo);
      await session.signInDemo(AppRole.owner);
      final UserProfile owner = session.profile!;

      // Fetch, toggle, and verify counts through the repository copies.
      final List<AppNotification> initial = await notificationRepo
          .getNotificationsFor(owner);
      expect(initial.where((AppNotification n) => !n.isRead).length, 2);
      await notificationRepo.markNotificationRead('n1');
      final List<AppNotification> afterOne = await notificationRepo
          .getNotificationsFor(owner);
      expect(afterOne.where((AppNotification n) => !n.isRead).length, 1);
      await notificationRepo.markAllNotificationsRead(owner);
      final List<AppNotification> afterAll = await notificationRepo
          .getNotificationsFor(owner);
      expect(afterAll.every((AppNotification n) => n.isRead), isTrue);
      expect(afterAll, hasLength(3));

      // Tenant notifications stay untouched.
      final List<AppNotification> tenantItems = await notificationRepo
          .getNotificationsFor(db.tenantProfile);
      expect(tenantItems.where((AppNotification n) => !n.isRead).length, 2);

      await session.updateProfile(
        displayName: '  Nena R. Reyes ',
        contactNumber: ' 0917 555 0000 ',
      );
      expect(session.profile!.displayName, 'Nena R. Reyes');
      expect(session.profile!.contactNumber, '0917 555 0000');
      await session.signOut();
      final AuthResult? restored = await authRepo.restoreSession();
      expect(restored, isNull);
      final AuthResult relogin = await authRepo.login(
        email: 'nena.reyes@gmail.com',
        password: MockAuthRepository.demoPassword,
      );
      expect(relogin.profile.displayName, 'Nena R. Reyes');
      expect(relogin.profile.contactNumber, '0917 555 0000');
    });
  });
}
