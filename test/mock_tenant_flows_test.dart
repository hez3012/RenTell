import 'package:flutter_test/flutter_test.dart';
import 'package:rentell/data/models/move_out_request.dart';
import 'package:rentell/data/models/occupancy_member.dart';
import 'package:rentell/data/models/room_condition.dart';
import 'package:rentell/data/repositories/auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_auth_repository.dart';
import 'package:rentell/data/repositories/mock/mock_database.dart';
import 'package:rentell/data/repositories/mock/mock_occupancy_repository.dart';
import 'package:rentell/data/repositories/mock/mock_room_condition_repository.dart';
import 'package:rentell/data/repositories/repository_exception.dart';

MoveOutRequest _moveOut({
  required String id,
  required String tenantProfileId,
  required DateTime requestedDepartureAt,
  MoveOutStatus status = MoveOutStatus.pendingReview,
  String tenantName = 'Jomar Santos',
}) {
  return MoveOutRequest(
    id: id,
    groupId: 'g1',
    groupName: 'Santos Family',
    roomLabel: 'Room 101',
    tenantName: tenantName,
    tenantProfileId: tenantProfileId,
    requestedDepartureAt: requestedDepartureAt,
    status: status,
    reason: 'Work or School Relocation',
  );
}

Matcher _throwsRepository() => throwsA(isA<RepositoryException>());

void main() {
  group('Tenant feature mock flows', () {
    late MockDatabase db;
    late MockAuthRepository authRepo;
    late MockOccupancyRepository occupancyRepo;
    late MockRoomConditionRepository conditionRepo;

    setUp(() {
      db = MockDatabase();
      authRepo = MockAuthRepository(db);
      occupancyRepo = MockOccupancyRepository(db);
      conditionRepo = MockRoomConditionRepository(db);
    });

    test('additional tenant demo account logs in and submits a validated move-out request', () async {
      final AuthResult login = await authRepo.login(
        email: 'jomar.santos@gmail.com',
        password: MockAuthRepository.demoPassword,
      );
      expect(login.profile.id, 'tenant-2');
      expect(login.enrollment, isNull);
      expect(login.profile.onboardingCompleted, isTrue);

      final group = await occupancyRepo.getActiveGroupForTenant('tenant-2');
      expect(group?.id, 'g1');
      final List<OccupancyMember> members = await occupancyRepo
          .getMembersForGroup('g1');
      final OccupancyMember jomar = members.firstWhere(
        (OccupancyMember m) => m.tenantProfileId == 'tenant-2',
      );
      expect(jomar.membershipType, MemberType.additional);
      expect(jomar.isActive, isTrue);

      // Designated Tenant Mika cannot submit a move-out request.
      await expectLater(
        occupancyRepo.submitMoveOutRequest(
          groupId: 'g1',
          tenantProfileId: 'tenant-1',
          requestedDepartureAt: DateTime.now().add(const Duration(days: 5)),
        ),
        _throwsRepository(),
      );

      // Seeded pending request mor1 belongs to Jomar; only his list shows it.
      final List<MoveOutRequest> jomarRequests = await occupancyRepo
          .getMoveOutRequestsForTenant(
            groupId: 'g1',
            tenantProfileId: 'tenant-2',
          );
      expect(jomarRequests.map((MoveOutRequest r) => r.id), <String>['mor1']);
      expect(
        await occupancyRepo.getMoveOutRequestsForTenant(
          groupId: 'g1',
          tenantProfileId: 'tenant-1',
        ),
        isEmpty,
      );

      // One outstanding request per tenant per group.
      final DateTime future = DateTime.now().add(const Duration(days: 10));
      await expectLater(
        occupancyRepo.submitMoveOutRequest(
          groupId: 'g1',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: future,
        ),
        _throwsRepository(),
      );

      // Withdrawing the seeded pending request releases the slot.
      final MoveOutRequest withdrawn = await occupancyRepo
          .withdrawMoveOutRequest('mor1', tenantProfileId: 'tenant-2');
      expect(withdrawn.status, MoveOutStatus.withdrawn);
      final List<MoveOutHistoryEntry> historyAfterWithdraw = await occupancyRepo
          .getMoveOutHistoryForRequest('mor1');
      expect(historyAfterWithdraw.last.eventType, MoveOutEventType.withdrawn);

      // Validation: future timestamp, valid reason, Other requires detail.
      await expectLater(
        occupancyRepo.submitMoveOutRequest(
          groupId: 'g1',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: DateTime.now().subtract(
            const Duration(minutes: 1),
          ),
        ),
        _throwsRepository(),
      );
      await expectLater(
        occupancyRepo.submitMoveOutRequest(
          groupId: 'g1',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: future,
          reasonOption: 'Not A Real Reason',
        ),
        _throwsRepository(),
      );
      await expectLater(
        occupancyRepo.submitMoveOutRequest(
          groupId: 'g1',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: future,
          reasonOption: 'Other',
          otherReason: '   ',
        ),
        _throwsRepository(),
      );
      await expectLater(
        occupancyRepo.submitMoveOutRequest(
          groupId: 'g1',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: future,
          message: 'x' * 501,
        ),
        _throwsRepository(),
      );

      final MoveOutRequest submitted = await occupancyRepo.submitMoveOutRequest(
        groupId: 'g1',
        tenantProfileId: 'tenant-2',
        requestedDepartureAt: future,
        reasonOption: 'Other',
        otherReason: '  Relocating abroad  ',
        message: '  Thank you for everything.  ',
      );
      expect(submitted.status, MoveOutStatus.pendingReview);
      expect(submitted.tenantProfileId, 'tenant-2');
      expect(submitted.tenantName, 'Jomar Santos');
      expect(submitted.groupName, 'Santos Family');
      expect(submitted.roomLabel, 'Room 101');
      expect(submitted.reason, 'Other');
      expect(submitted.otherReason, 'Relocating abroad');
      expect(submitted.reasonDisplay, 'Other — Relocating abroad');
      expect(submitted.message, 'Thank you for everything.');
      expect(submitted.isOutstanding, isTrue);

      final List<MoveOutHistoryEntry> submittedHistory = await occupancyRepo
          .getMoveOutHistoryForRequest(submitted.id);
      expect(submittedHistory, hasLength(1));
      expect(submittedHistory.first.eventType, MoveOutEventType.submitted);
      expect(submittedHistory.first.actorName, 'Jomar Santos');
      expect(submittedHistory.first.actorRole, 'Additional Tenant');

      // A second outstanding request is blocked until this one is resolved.
      await expectLater(
        occupancyRepo.submitMoveOutRequest(
          groupId: 'g1',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: future,
        ),
        _throwsRepository(),
      );
    });

    test(
      'withdraw and pending expiry guards; expired requests cannot be reviewed',
      () async {
        // Another tenant cannot withdraw Jomar's request.
        await expectLater(
          occupancyRepo.withdrawMoveOutRequest(
            'mor1',
            tenantProfileId: 'tenant-1',
          ),
          _throwsRepository(),
        );

        // Pending request whose requested departure already passed expires.
        db.moveOutRequests.add(
          _moveOut(
            id: 'mor-past',
            tenantProfileId: 'tenant-2',
            requestedDepartureAt: DateTime.now().subtract(
              const Duration(hours: 1),
            ),
          ),
        );
        final MoveOutRequest? expired = await occupancyRepo
            .getMoveOutRequestById('mor-past');
        expect(expired?.status, MoveOutStatus.expired);
        final List<MoveOutHistoryEntry> expiredHistory = await occupancyRepo
            .getMoveOutHistoryForRequest('mor-past');
        expect(expiredHistory, hasLength(1));
        expect(expiredHistory.first.eventType, MoveOutEventType.expired);
        expect(expiredHistory.first.actorRole, 'System');

        // Expired cannot be approved/rejected or withdrawn.
        await expectLater(
          occupancyRepo.reviewMoveOutRequest(
            'mor-past',
            approve: true,
            approvedDepartureAt: DateTime.now().add(const Duration(days: 3)),
          ),
          _throwsRepository(),
        );
        await expectLater(
          occupancyRepo.withdrawMoveOutRequest(
            'mor-past',
            tenantProfileId: 'tenant-2',
          ),
          _throwsRepository(),
        );

        // Withdraw only works while Pending Review, and only once.
        final MoveOutRequest withdrawn = await occupancyRepo
            .withdrawMoveOutRequest('mor1', tenantProfileId: 'tenant-2');
        expect(withdrawn.status, MoveOutStatus.withdrawn);
        expect(withdrawn.acknowledgedAt, isNull);
        await expectLater(
          occupancyRepo.withdrawMoveOutRequest(
            'mor1',
            tenantProfileId: 'tenant-2',
          ),
          _throwsRepository(),
        );
        await expectLater(
          occupancyRepo.reviewMoveOutRequest(
            'mor1',
            approve: true,
            approvedDepartureAt: DateTime.now().add(const Duration(days: 3)),
          ),
          _throwsRepository(),
        );
      },
    );

    test('adjusted approval is acknowledged by the tenant; cancellation requires written reason', () async {
      final DateTime requested = DateTime.now().add(const Duration(days: 8));
      final DateTime adjusted = DateTime.now().add(const Duration(days: 10));
      db.moveOutRequests.add(
        _moveOut(
          id: 'mor-adjust',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: requested,
        ),
      );

      final MoveOutRequest approved = await occupancyRepo.reviewMoveOutRequest(
        'mor-adjust',
        approve: true,
        approvedDepartureAt: adjusted,
      );
      expect(approved.status, MoveOutStatus.approvedScheduled);
      expect(approved.currentApprovedDepartureAt, adjusted);
      expect(approved.effectiveDepartureAt, adjusted);
      expect(approved.wasAdjusted, isTrue);
      expect(approved.acknowledgedAt, isNull);

      final List<MoveOutHistoryEntry> approvedHistory = await occupancyRepo
          .getMoveOutHistoryForRequest('mor-adjust');
      expect(approvedHistory.last.eventType, MoveOutEventType.approved);
      expect(approvedHistory.last.actorRole, 'Owner');

      // Only the owning tenant can acknowledge; Additional Tenant Jomar.
      await expectLater(
        occupancyRepo.acknowledgeMoveOutSchedule(
          'mor-adjust',
          tenantProfileId: 'tenant-1',
        ),
        _throwsRepository(),
      );
      final MoveOutRequest acknowledged = await occupancyRepo
          .acknowledgeMoveOutSchedule(
            'mor-adjust',
            tenantProfileId: 'tenant-2',
          );
      expect(acknowledged.status, MoveOutStatus.approvedScheduled);
      expect(acknowledged.acknowledgedAt, isNotNull);
      final List<MoveOutHistoryEntry> ackHistory = await occupancyRepo
          .getMoveOutHistoryForRequest('mor-adjust');
      expect(ackHistory.last.eventType, MoveOutEventType.acknowledged);
      expect(ackHistory.last.note, contains('Adjusted'));
      await expectLater(
        occupancyRepo.acknowledgeMoveOutSchedule(
          'mor-adjust',
          tenantProfileId: 'tenant-2',
        ),
        _throwsRepository(),
      );

      // Owner cancellation requires a written reason and is final.
      await expectLater(
        occupancyRepo.cancelApprovedMoveOut('mor-adjust', reason: '  '),
        _throwsRepository(),
      );
      final MoveOutRequest cancelled = await occupancyRepo
          .cancelApprovedMoveOut(
            'mor-adjust',
            reason: 'Tenant decided to stay.',
          );
      expect(cancelled.status, MoveOutStatus.cancelled);
      expect(cancelled.decisionReason, 'Tenant decided to stay.');
      final List<MoveOutHistoryEntry> cancelHistory = await occupancyRepo
          .getMoveOutHistoryForRequest('mor-adjust');
      expect(cancelHistory.last.eventType, MoveOutEventType.cancelled);
      await expectLater(
        occupancyRepo.acknowledgeMoveOutSchedule(
          'mor-adjust',
          tenantProfileId: 'tenant-2',
        ),
        _throwsRepository(),
      );

      // Rejection history is recorded with the Owner's written reason.
      db.moveOutRequests.add(
        _moveOut(
          id: 'mor-reject',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: requested,
        ),
      );
      final MoveOutRequest rejected = await occupancyRepo.reviewMoveOutRequest(
        'mor-reject',
        approve: false,
        rejectionReason: 'Lease still active until March.',
      );
      expect(rejected.status, MoveOutStatus.rejected);
      final List<MoveOutHistoryEntry> rejectedHistory = await occupancyRepo
          .getMoveOutHistoryForRequest('mor-reject');
      expect(rejectedHistory.last.eventType, MoveOutEventType.rejected);
      expect(rejectedHistory.last.note, 'Lease still active until March.');

      // Cancellation is impossible once the effective departure has passed.
      db.moveOutRequests.add(
        _moveOut(
          id: 'mor-overdue',
          tenantProfileId: 'tenant-2',
          requestedDepartureAt: DateTime.now().subtract(
            const Duration(days: 2),
          ),
          status: MoveOutStatus.approvedScheduled,
        ),
      );
      await expectLater(
        occupancyRepo.cancelApprovedMoveOut('mor-overdue', reason: 'Too late'),
        _throwsRepository(),
      );
    });

    test('only the active Designated Tenant can acknowledge a published room condition', () async {
      // Additional Tenant Jomar cannot acknowledge.
      await expectLater(
        conditionRepo.acknowledgeRecord(
          recordId: 'rc1',
          tenantProfileId: 'tenant-2',
          note: 'Looks fine.',
        ),
        _throwsRepository(),
      );

      // Note is bounded.
      await expectLater(
        conditionRepo.acknowledgeRecord(
          recordId: 'rc1',
          tenantProfileId: 'tenant-1',
          note: 'x' * 301,
        ),
        _throwsRepository(),
      );

      // Draft records are invisible/unacknowledgeable.
      final RoomConditionRecord draft = await conditionRepo.saveRecord(
        groupId: 'g3',
        items: const <RoomConditionItem>[
          RoomConditionItem(
            id: '',
            recordId: '',
            itemName: 'Electric fan',
            condition: RoomItemCondition.good,
          ),
        ],
      );
      expect(draft.status, RoomConditionStatus.draft);
      await expectLater(
        conditionRepo.acknowledgeRecord(
          recordId: draft.id,
          tenantProfileId: 'tenant-1',
        ),
        _throwsRepository(),
      );

      // Designated Tenant Mika acknowledges rc1 with an optional trimmed note.
      final RoomConditionRecord acknowledged = await conditionRepo
          .acknowledgeRecord(
            recordId: 'rc1',
            tenantProfileId: 'tenant-1',
            note: '  All items match what we saw at move-in.  ',
          );
      expect(acknowledged.status, RoomConditionStatus.acknowledged);
      expect(acknowledged.acknowledgedAt, isNotNull);
      expect(
        acknowledged.tenantNote,
        'All items match what we saw at move-in.',
      );
      expect(await conditionRepo.getItemsForRecord('rc1'), hasLength(8));

      // Acknowledged records are final and locked.
      await expectLater(
        conditionRepo.acknowledgeRecord(
          recordId: 'rc1',
          tenantProfileId: 'tenant-1',
        ),
        _throwsRepository(),
      );
      await expectLater(
        conditionRepo.acknowledgeRecord(
          recordId: 'rc2',
          tenantProfileId: 'tenant-1',
        ),
        _throwsRepository(),
      );
      await expectLater(
        conditionRepo.saveRecord(
          recordId: 'rc1',
          groupId: 'g1',
          items: const <RoomConditionItem>[],
        ),
        _throwsRepository(),
      );
    });
  });
}
