import 'dart:math';

import '../../models/enrollment_request.dart';
import '../../models/invitation.dart';
import '../../models/move_out_request.dart';
import '../../models/occupancy_group.dart';
import '../../models/occupancy_member.dart';
import '../../models/property.dart';
import '../../models/room.dart';
import '../occupancy_repository.dart';
import '../repository_exception.dart';
import 'mock_database.dart';

class MockOccupancyRepository implements OccupancyRepository {
  MockOccupancyRepository(this._db);

  final MockDatabase _db;

  static const String _codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  Future<void> _delay([int milliseconds = 250]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  @override
  Future<List<OccupancyGroup>> getGroupsForOwner(String ownerId) async {
    final List<String> ids = _db.groupIdsForOwner(ownerId);
    return _db.groups.where((OccupancyGroup g) => ids.contains(g.id)).toList();
  }

  @override
  Future<OccupancyGroup?> getGroupById(String groupId) async {
    for (final OccupancyGroup group in _db.groups) {
      if (group.id == groupId) return group;
    }
    return null;
  }

  @override
  Future<OccupancyGroup?> getGroupForRoom(String roomId) async {
    for (final OccupancyGroup group in _db.groups) {
      if (group.roomId == roomId &&
          (group.status == OccupancyStatus.active ||
              group.status == OccupancyStatus.setup)) {
        return group;
      }
    }
    return null;
  }

  @override
  Future<OccupancyGroup?> getActiveGroupForTenant(String tenantId) async {
    for (final OccupancyMember member in _db.members) {
      if (member.tenantProfileId == tenantId && member.isActive) {
        for (final OccupancyGroup group in _db.groups) {
          if (group.id == member.groupId &&
              group.status == OccupancyStatus.active) {
            return group;
          }
        }
      }
    }
    return null;
  }

  @override
  Future<List<OccupancyMember>> getMembersForGroup(String groupId) async {
    return _db.members
        .where((OccupancyMember m) => m.groupId == groupId)
        .toList();
  }

  @override
  Future<OccupancyGroup> createOccupancyGroup({
    required String roomId,
    required String groupName,
    required int monthlyRentCentavos,
    required int dueDay,
  }) async {
    await _delay(350);
    final String trimmedName = groupName.trim();
    if (trimmedName.isEmpty) {
      throw const RepositoryException('Group alias is required.');
    }
    if (monthlyRentCentavos <= 0) {
      throw const RepositoryException('Monthly rent must be greater than ₱0.');
    }
    if (dueDay < 1 || dueDay > 31) {
      throw const RepositoryException('Due day must be between 1 and 31.');
    }
    final int roomIndex = _db.rooms.indexWhere((Room r) => r.id == roomId);
    if (roomIndex == -1) {
      throw const RepositoryException('Room no longer exists.');
    }
    final Room room = _db.rooms[roomIndex];
    if (room.archived) {
      throw const RepositoryException(
        'Archived rooms cannot receive a new occupancy group.',
      );
    }
    final Property? property = _propertyById(room.propertyId);
    if (property == null || property.status == PropertyStatus.archived) {
      throw const RepositoryException(
        'Rooms of archived properties cannot receive a new occupancy group.',
      );
    }
    final bool alreadyBusy = _db.groups.any(
      (OccupancyGroup g) =>
          g.roomId == roomId &&
          (g.status == OccupancyStatus.setup ||
              g.status == OccupancyStatus.active),
    );
    if (alreadyBusy || room.availability != RoomAvailability.vacant) {
      throw const RepositoryException(
        'This room already has an active or setup occupancy group.',
      );
    }
    final OccupancyGroup group = OccupancyGroup(
      id: 'g-${DateTime.now().microsecondsSinceEpoch}',
      roomId: roomId,
      roomLabel: room.label,
      groupName: trimmedName,
      status: OccupancyStatus.setup,
      monthlyRentCentavos: monthlyRentCentavos,
      dueDay: dueDay,
    );
    _db.groups.add(group);
    _db.rooms[roomIndex] = _copyRoom(
      room,
      availability: RoomAvailability.reserved,
    );
    return group;
  }

  @override
  Future<void> cancelGroupSetup(String groupId) async {
    await _delay(250);
    final int groupIndex = _db.groups.indexWhere(
      (OccupancyGroup g) => g.id == groupId,
    );
    if (groupIndex == -1) {
      throw const RepositoryException('Occupancy group no longer exists.');
    }
    final OccupancyGroup group = _db.groups[groupIndex];
    if (group.status != OccupancyStatus.setup) {
      throw const RepositoryException('Only a setup group can be cancelled.');
    }
    _db.groups[groupIndex] = group.copyWith(status: OccupancyStatus.cancelled);
    _revokeActiveInvitations(groupId);
    _freeRoomIfNoActiveGroup(group.roomId);
  }

  @override
  Future<void> closeOccupancyGroup(String groupId) async {
    await _delay(350);
    final int groupIndex = _db.groups.indexWhere(
      (OccupancyGroup g) => g.id == groupId,
    );
    if (groupIndex == -1) {
      throw const RepositoryException('Occupancy group no longer exists.');
    }
    final OccupancyGroup group = _db.groups[groupIndex];
    if (group.status != OccupancyStatus.active) {
      throw const RepositoryException('Only an active group can be closed.');
    }
    final DateTime now = DateTime.now();
    _db.groups[groupIndex] = group.copyWith(status: OccupancyStatus.closed);
    for (int i = 0; i < _db.members.length; i++) {
      final OccupancyMember member = _db.members[i];
      if (member.groupId == groupId && member.isActive) {
        _db.members[i] = member.copyWith(leftAt: now);
      }
    }
    _revokeActiveInvitations(groupId);
    for (int i = 0; i < _db.enrollmentRequests.length; i++) {
      final EnrollmentRequest request = _db.enrollmentRequests[i];
      if (request.groupId == groupId &&
          request.status == EnrollmentRequestStatus.pending) {
        _db.enrollmentRequests[i] = request.copyWith(
          status: EnrollmentRequestStatus.cancelled,
          reviewedAt: now,
        );
      }
    }
    _freeRoomIfNoActiveGroup(group.roomId);
  }

  @override
  Future<List<Invitation>> getInvitationsForGroup(String groupId) async {
    await _delay(100);
    _expireInvitations();
    return _db.invitations
        .where((Invitation i) => i.groupId == groupId)
        .toList()
      ..sort(
        (Invitation a, Invitation b) => b.createdAt.compareTo(a.createdAt),
      );
  }

  @override
  Future<Invitation> generateInvitation(String groupId) async {
    await _delay(300);
    final OccupancyGroup? group = await getGroupById(groupId);
    if (group == null) {
      throw const RepositoryException('Occupancy group no longer exists.');
    }
    if (group.status != OccupancyStatus.setup &&
        group.status != OccupancyStatus.active) {
      throw const RepositoryException(
        'Invitations can only be generated for setup or active groups.',
      );
    }
    final DateTime now = DateTime.now();
    if (group.status == OccupancyStatus.setup) {
      _revokeActiveInvitations(groupId);
    }
    final Invitation invitation = Invitation(
      id: 'inv-${now.microsecondsSinceEpoch}',
      groupId: groupId,
      code: _generateUniqueCode(),
      status: InvitationStatus.active,
      createdAt: now,
      expiresAt: now.add(const Duration(days: 7)),
    );
    _db.invitations.add(invitation);
    return invitation;
  }

  @override
  Future<void> revokeInvitation(String invitationId) async {
    await _delay(200);
    final int index = _db.invitations.indexWhere(
      (Invitation i) => i.id == invitationId,
    );
    if (index == -1) {
      throw const RepositoryException('Invitation no longer exists.');
    }
    final Invitation invitation = _db.invitations[index];
    if (invitation.status != InvitationStatus.active) {
      throw const RepositoryException(
        'Only active invitations can be revoked.',
      );
    }
    _db.invitations[index] = invitation.copyWith(
      status: InvitationStatus.revoked,
      revokedAt: DateTime.now(),
    );
  }

  @override
  Future<List<EnrollmentRequest>> getEnrollmentRequestsForGroup(
    String groupId,
  ) async {
    await _delay(100);
    return _db.enrollmentRequests
        .where((EnrollmentRequest r) => r.groupId == groupId)
        .toList()
      ..sort(
        (EnrollmentRequest a, EnrollmentRequest b) =>
            b.createdAt.compareTo(a.createdAt),
      );
  }

  @override
  Future<void> reviewEnrollmentRequest(
    String requestId, {
    required bool accept,
  }) async {
    await _delay(350);
    final int requestIndex = _db.enrollmentRequests.indexWhere(
      (EnrollmentRequest r) => r.id == requestId,
    );
    if (requestIndex == -1) {
      throw const RepositoryException('Enrollment request no longer exists.');
    }
    final EnrollmentRequest request = _db.enrollmentRequests[requestIndex];
    if (request.status != EnrollmentRequestStatus.pending) {
      throw const RepositoryException(
        'This enrollment request has already been reviewed.',
      );
    }
    final int groupIndex = _db.groups.indexWhere(
      (OccupancyGroup g) => g.id == request.groupId,
    );
    if (groupIndex == -1) {
      throw const RepositoryException('Occupancy group no longer exists.');
    }
    final OccupancyGroup group = _db.groups[groupIndex];
    if (group.status != OccupancyStatus.setup &&
        group.status != OccupancyStatus.active) {
      throw const RepositoryException(
        'This occupancy group is no longer accepting members.',
      );
    }
    final DateTime now = DateTime.now();
    if (!accept) {
      _db.enrollmentRequests[requestIndex] = request.copyWith(
        status: EnrollmentRequestStatus.rejected,
        reviewedAt: now,
      );
      return;
    }

    MemberType membershipType = MemberType.additional;
    if (group.status == OccupancyStatus.setup) {
      membershipType = MemberType.designated;
      _db.groups[groupIndex] = group.copyWith(status: OccupancyStatus.active);
      final int roomIndex = _db.rooms.indexWhere(
        (Room r) => r.id == group.roomId,
      );
      if (roomIndex != -1) {
        _db.rooms[roomIndex] = _copyRoom(
          _db.rooms[roomIndex],
          availability: RoomAvailability.occupied,
        );
      }
    }
    _db.members.add(
      OccupancyMember(
        id: 'mem-${now.microsecondsSinceEpoch}',
        groupId: group.id,
        tenantProfileId: request.tenantProfileId,
        displayName: request.tenantName,
        membershipType: membershipType,
        joinedAt: now,
      ),
    );
    _db.enrollmentRequests[requestIndex] = request.copyWith(
      status: EnrollmentRequestStatus.accepted,
      reviewedAt: now,
    );
  }

  @override
  Future<List<MoveOutRequest>> getMoveOutRequestsForOwner(
    String ownerId,
  ) async {
    _expirePendingMoveOuts();
    final List<String> ids = _db.groupIdsForOwner(ownerId);
    return _db.moveOutRequests
        .where((MoveOutRequest r) => ids.contains(r.groupId))
        .toList();
  }

  @override
  Future<List<MoveOutRequest>> getMoveOutRequestsForGroup(
    String groupId,
  ) async {
    _expirePendingMoveOuts();
    return _db.moveOutRequests
        .where((MoveOutRequest r) => r.groupId == groupId)
        .toList();
  }

  @override
  Future<MoveOutRequest?> getMoveOutRequestById(String requestId) async {
    _expirePendingMoveOuts();
    for (final MoveOutRequest request in _db.moveOutRequests) {
      if (request.id == requestId) return request;
    }
    return null;
  }

  @override
  Future<MoveOutRequest> reviewMoveOutRequest(
    String requestId, {
    required bool approve,
    DateTime? approvedDepartureAt,
    String? rejectionReason,
  }) async {
    await _delay(350);
    _expirePendingMoveOuts();
    final int index = _db.moveOutRequests.indexWhere(
      (MoveOutRequest r) => r.id == requestId,
    );
    if (index == -1) {
      throw const RepositoryException('Move-out request no longer exists.');
    }
    final MoveOutRequest request = _db.moveOutRequests[index];
    if (request.status != MoveOutStatus.pendingReview) {
      throw const RepositoryException(
        'Only a Pending Review request can be approved or rejected.',
      );
    }
    if (approve) {
      final DateTime departure =
          approvedDepartureAt ?? request.requestedDepartureAt;
      if (!departure.isAfter(DateTime.now())) {
        throw const RepositoryException(
          'The approved departure date and time must be in the future.',
        );
      }
      final MoveOutRequest updated = request.copyWith(
        status: MoveOutStatus.approvedScheduled,
        currentApprovedDepartureAt: departure,
      );
      _db.moveOutRequests[index] = updated;
      _addMoveOutHistory(
        request: updated,
        eventType: MoveOutEventType.approved,
        fromStatus: MoveOutStatus.pendingReview,
        toStatus: MoveOutStatus.approvedScheduled,
        actorName: 'Owner',
        actorRole: 'Owner',
        note: departure == request.requestedDepartureAt
            ? 'Approved the requested departure schedule.'
            : 'Approved an adjusted departure schedule.',
      );
      return updated;
    }
    final String reason = (rejectionReason ?? '').trim();
    if (reason.isEmpty) {
      throw const RepositoryException(
        'A written reason is required to reject a move-out request.',
      );
    }
    final MoveOutRequest updated = request.copyWith(
      status: MoveOutStatus.rejected,
      decisionReason: reason,
    );
    _db.moveOutRequests[index] = updated;
    _addMoveOutHistory(
      request: updated,
      eventType: MoveOutEventType.rejected,
      fromStatus: MoveOutStatus.pendingReview,
      toStatus: MoveOutStatus.rejected,
      actorName: 'Owner',
      actorRole: 'Owner',
      note: reason,
    );
    return updated;
  }

  @override
  Future<MoveOutRequest> cancelApprovedMoveOut(
    String requestId, {
    required String reason,
  }) async {
    await _delay(350);
    final int index = _db.moveOutRequests.indexWhere(
      (MoveOutRequest r) => r.id == requestId,
    );
    if (index == -1) {
      throw const RepositoryException('Move-out request no longer exists.');
    }
    final MoveOutRequest request = _db.moveOutRequests[index];
    if (request.status != MoveOutStatus.approvedScheduled) {
      throw const RepositoryException(
        'Only an Approved – Scheduled request can be cancelled.',
      );
    }
    if (!DateTime.now().isBefore(request.effectiveDepartureAt)) {
      throw const RepositoryException(
        'The approved departure time has been reached; the request can no longer be cancelled.',
      );
    }
    final String trimmed = reason.trim();
    if (trimmed.isEmpty) {
      throw const RepositoryException(
        'A written reason is required to cancel an approved request.',
      );
    }
    final MoveOutRequest updated = request.copyWith(
      status: MoveOutStatus.cancelled,
      decisionReason: trimmed,
    );
    _db.moveOutRequests[index] = updated;
    _addMoveOutHistory(
      request: updated,
      eventType: MoveOutEventType.cancelled,
      fromStatus: MoveOutStatus.approvedScheduled,
      toStatus: MoveOutStatus.cancelled,
      actorName: 'Owner',
      actorRole: 'Owner',
      note: trimmed,
    );
    return updated;
  }

  // ---- Tenant move-out request methods ----

  @override
  Future<List<MoveOutRequest>> getMoveOutRequestsForTenant({
    required String groupId,
    required String tenantProfileId,
  }) async {
    _expirePendingMoveOuts();
    final List<MoveOutRequest> items =
        _db.moveOutRequests
            .where(
              (MoveOutRequest r) =>
                  r.groupId == groupId && r.tenantProfileId == tenantProfileId,
            )
            .toList()
          ..sort(
            (MoveOutRequest a, MoveOutRequest b) =>
                b.requestedDepartureAt.compareTo(a.requestedDepartureAt),
          );
    return items;
  }

  @override
  Future<MoveOutRequest> submitMoveOutRequest({
    required String groupId,
    required String tenantProfileId,
    required DateTime requestedDepartureAt,
    String? reasonOption,
    String? otherReason,
    String? message,
  }) async {
    await _delay(350);
    _expirePendingMoveOuts();
    final OccupancyGroup? group = await getGroupById(groupId);
    if (group == null || group.status != OccupancyStatus.active) {
      throw const RepositoryException(
        'Move-out requests are only available for your active occupancy group.',
      );
    }
    final OccupancyMember? member = _activeMemberForProfile(
      groupId,
      tenantProfileId,
    );
    if (member == null) {
      throw const RepositoryException(
        'You are not an active member of this occupancy group.',
      );
    }
    if (member.membershipType != MemberType.additional) {
      throw const RepositoryException(
        'Only an Additional Tenant can submit a move-out request. The Designated Tenant should coordinate with the Owner.',
      );
    }
    final DateTime now = DateTime.now();
    if (!requestedDepartureAt.isAfter(now)) {
      throw const RepositoryException(
        'The requested departure date and time must be in the future.',
      );
    }
    final bool hasOutstanding = _db.moveOutRequests.any(
      (MoveOutRequest r) =>
          r.groupId == groupId &&
          r.tenantProfileId == tenantProfileId &&
          r.isOutstanding,
    );
    if (hasOutstanding) {
      throw const RepositoryException(
        'You already have an outstanding move-out request for this group.',
      );
    }
    String? reason = (reasonOption ?? '').trim();
    if (reason.isEmpty) reason = null;
    if (reason != null && !moveOutReasonOptions.contains(reason)) {
      throw const RepositoryException('Select a valid reason for moving out.');
    }
    String? other = (otherReason ?? '').trim();
    if (other.isEmpty || reason != 'Other') {
      other = null;
    }
    if (reason == 'Other' && other == null) {
      throw const RepositoryException(
        'Please specify the other reason for moving out.',
      );
    }
    if (other != null && other.length > 200) {
      throw const RepositoryException(
        'The other reason must be 200 characters or fewer.',
      );
    }
    String? trimmedMessage = (message ?? '').trim();
    if (trimmedMessage.isEmpty) trimmedMessage = null;
    if (trimmedMessage != null && trimmedMessage.length > 500) {
      throw const RepositoryException(
        'The message to the Owner must be 500 characters or fewer.',
      );
    }
    final MoveOutRequest request = MoveOutRequest(
      id: 'mor-${now.microsecondsSinceEpoch}',
      groupId: group.id,
      groupName: group.groupName,
      roomLabel: group.roomLabel,
      tenantName: member.displayName,
      tenantProfileId: tenantProfileId,
      requestedDepartureAt: requestedDepartureAt,
      status: MoveOutStatus.pendingReview,
      reason: reason,
      otherReason: other,
      message: trimmedMessage,
    );
    _db.moveOutRequests.add(request);
    _addMoveOutHistory(
      request: request,
      eventType: MoveOutEventType.submitted,
      toStatus: MoveOutStatus.pendingReview,
      actorName: member.displayName,
      actorRole: 'Additional Tenant',
      note: 'Request submitted.',
    );
    return request;
  }

  @override
  Future<MoveOutRequest> withdrawMoveOutRequest(
    String requestId, {
    required String tenantProfileId,
  }) async {
    await _delay(350);
    _expirePendingMoveOuts();
    final int index = _db.moveOutRequests.indexWhere(
      (MoveOutRequest r) => r.id == requestId,
    );
    if (index == -1) {
      throw const RepositoryException('Move-out request no longer exists.');
    }
    final MoveOutRequest request = _db.moveOutRequests[index];
    if (request.tenantProfileId != tenantProfileId) {
      throw const RepositoryException(
        'You can only withdraw your own move-out request.',
      );
    }
    if (request.status != MoveOutStatus.pendingReview) {
      throw const RepositoryException(
        'Only a Pending Review request can be withdrawn.',
      );
    }
    final MoveOutRequest updated = request.copyWith(
      status: MoveOutStatus.withdrawn,
    );
    _db.moveOutRequests[index] = updated;
    _addMoveOutHistory(
      request: updated,
      eventType: MoveOutEventType.withdrawn,
      fromStatus: MoveOutStatus.pendingReview,
      toStatus: MoveOutStatus.withdrawn,
      actorName: request.tenantName,
      actorRole: 'Additional Tenant',
      note: 'Request withdrawn by Tenant.',
    );
    return updated;
  }

  @override
  Future<MoveOutRequest> acknowledgeMoveOutSchedule(
    String requestId, {
    required String tenantProfileId,
  }) async {
    await _delay(350);
    _expirePendingMoveOuts();
    final int index = _db.moveOutRequests.indexWhere(
      (MoveOutRequest r) => r.id == requestId,
    );
    if (index == -1) {
      throw const RepositoryException('Move-out request no longer exists.');
    }
    final MoveOutRequest request = _db.moveOutRequests[index];
    if (request.tenantProfileId != tenantProfileId) {
      throw const RepositoryException(
        'You can only acknowledge your own departure schedule.',
      );
    }
    if (request.status != MoveOutStatus.approvedScheduled) {
      throw const RepositoryException(
        'Only an Approved – Scheduled request can be acknowledged.',
      );
    }
    final DateTime now = DateTime.now();
    if (!now.isBefore(request.effectiveDepartureAt)) {
      throw const RepositoryException(
        'The approved departure time has been reached; the schedule can no longer be acknowledged.',
      );
    }
    if (request.acknowledgedAt != null) {
      throw const RepositoryException(
        'This departure schedule has already been acknowledged.',
      );
    }
    final MoveOutRequest updated = request.copyWith(acknowledgedAt: now);
    _db.moveOutRequests[index] = updated;
    _addMoveOutHistory(
      request: updated,
      eventType: MoveOutEventType.acknowledged,
      fromStatus: MoveOutStatus.approvedScheduled,
      toStatus: MoveOutStatus.approvedScheduled,
      actorName: request.tenantName,
      actorRole: 'Additional Tenant',
      note: request.wasAdjusted
          ? 'Adjusted departure schedule acknowledged.'
          : 'Departure schedule acknowledged.',
    );
    return updated;
  }

  @override
  Future<List<MoveOutHistoryEntry>> getMoveOutHistoryForRequest(
    String requestId,
  ) async {
    final List<MoveOutHistoryEntry> entries =
        _db.moveOutHistory
            .where((MoveOutHistoryEntry e) => e.requestId == requestId)
            .toList()
          ..sort(
            (MoveOutHistoryEntry a, MoveOutHistoryEntry b) =>
                a.createdAt.compareTo(b.createdAt),
          );
    return entries;
  }

  @override
  Future<void> removeMember(String memberId) async {
    await _delay(300);
    final int index = _db.members.indexWhere(
      (OccupancyMember m) => m.id == memberId,
    );
    if (index == -1) {
      throw const RepositoryException('Member no longer exists.');
    }
    final OccupancyMember member = _db.members[index];
    if (!member.isActive) {
      throw const RepositoryException('This member has already left.');
    }
    if (member.membershipType == MemberType.designated) {
      throw const RepositoryException(
        'Replace the Designated Tenant first, or close the occupancy group.',
      );
    }
    _db.members[index] = member.copyWith(leftAt: DateTime.now());
  }

  @override
  Future<void> replaceDesignatedTenant({
    required String groupId,
    required String leavingMemberId,
    required String newDesignatedMemberId,
  }) async {
    await _delay(350);
    final OccupancyGroup? group = await getGroupById(groupId);
    if (group == null || group.status != OccupancyStatus.active) {
      throw const RepositoryException(
        'Designated Tenant replacement is only available for active groups.',
      );
    }
    final int leavingIndex = _db.members.indexWhere(
      (OccupancyMember m) =>
          m.id == leavingMemberId &&
          m.groupId == groupId &&
          m.isActive &&
          m.membershipType == MemberType.designated,
    );
    if (leavingIndex == -1) {
      throw const RepositoryException(
        'The current Designated Tenant could not be found.',
      );
    }
    final int replacementIndex = _db.members.indexWhere(
      (OccupancyMember m) =>
          m.id == newDesignatedMemberId &&
          m.groupId == groupId &&
          m.isActive &&
          m.membershipType == MemberType.additional,
    );
    if (replacementIndex == -1) {
      throw const RepositoryException(
        'Choose an active Additional Tenant of this group as the replacement.',
      );
    }
    final DateTime now = DateTime.now();
    _db.members[leavingIndex] = _db.members[leavingIndex].copyWith(leftAt: now);
    _db.members[replacementIndex] = _db.members[replacementIndex].copyWith(
      membershipType: MemberType.designated,
    );
  }

  // ---- helpers ----

  OccupancyMember? _activeMemberForProfile(
    String groupId,
    String tenantProfileId,
  ) {
    for (final OccupancyMember member in _db.members) {
      if (member.groupId == groupId &&
          member.tenantProfileId == tenantProfileId &&
          member.isActive) {
        return member;
      }
    }
    return null;
  }

  void _expirePendingMoveOuts() {
    final DateTime now = DateTime.now();
    for (int i = 0; i < _db.moveOutRequests.length; i++) {
      final MoveOutRequest request = _db.moveOutRequests[i];
      if (request.status == MoveOutStatus.pendingReview &&
          !request.requestedDepartureAt.isAfter(now)) {
        final MoveOutRequest updated = request.copyWith(
          status: MoveOutStatus.expired,
        );
        _db.moveOutRequests[i] = updated;
        _addMoveOutHistory(
          request: updated,
          eventType: MoveOutEventType.expired,
          fromStatus: MoveOutStatus.pendingReview,
          toStatus: MoveOutStatus.expired,
          actorName: 'System',
          actorRole: 'System',
          note: 'Requested departure time passed without an Owner decision.',
        );
      }
    }
  }

  void _addMoveOutHistory({
    required MoveOutRequest request,
    required MoveOutEventType eventType,
    required String actorName,
    required String actorRole,
    MoveOutStatus? fromStatus,
    MoveOutStatus? toStatus,
    String? note,
  }) {
    final DateTime now = DateTime.now();
    _db.moveOutHistory.add(
      MoveOutHistoryEntry(
        id: 'mh-${now.microsecondsSinceEpoch}-${_db.moveOutHistory.length}',
        requestId: request.id,
        eventType: eventType,
        fromStatus: fromStatus,
        toStatus: toStatus,
        actorName: actorName,
        actorRole: actorRole,
        note: note,
        createdAt: now,
      ),
    );
  }

  Property? _propertyById(String id) {
    for (final Property property in _db.properties) {
      if (property.id == id) return property;
    }
    return null;
  }

  Room _copyRoom(Room room, {RoomAvailability? availability, bool? archived}) {
    return Room(
      id: room.id,
      propertyId: room.propertyId,
      label: room.label,
      description: room.description,
      availability: availability ?? room.availability,
      archived: archived ?? room.archived,
    );
  }

  void _revokeActiveInvitations(String groupId) {
    final DateTime now = DateTime.now();
    for (int i = 0; i < _db.invitations.length; i++) {
      final Invitation invitation = _db.invitations[i];
      if (invitation.groupId == groupId &&
          invitation.status == InvitationStatus.active) {
        _db.invitations[i] = invitation.copyWith(
          status: InvitationStatus.revoked,
          revokedAt: now,
        );
      }
    }
  }

  void _expireInvitations() {
    final DateTime now = DateTime.now();
    for (int i = 0; i < _db.invitations.length; i++) {
      final Invitation invitation = _db.invitations[i];
      if (invitation.status == InvitationStatus.active &&
          !invitation.expiresAt.isAfter(now)) {
        _db.invitations[i] = invitation.copyWith(
          status: InvitationStatus.expired,
        );
      }
    }
  }

  void _freeRoomIfNoActiveGroup(String roomId) {
    final bool stillBusy = _db.groups.any(
      (OccupancyGroup g) =>
          g.roomId == roomId &&
          (g.status == OccupancyStatus.setup ||
              g.status == OccupancyStatus.active),
    );
    if (stillBusy) return;
    final int roomIndex = _db.rooms.indexWhere((Room r) => r.id == roomId);
    if (roomIndex != -1) {
      _db.rooms[roomIndex] = _copyRoom(
        _db.rooms[roomIndex],
        availability: RoomAvailability.vacant,
      );
    }
  }

  String _generateUniqueCode() {
    final Random random = Random.secure();
    String code;
    do {
      code = List<String>.generate(
        8,
        (_) => _codeAlphabet[random.nextInt(_codeAlphabet.length)],
      ).join();
    } while (_db.invitations.any((Invitation i) => i.code == code));
    return code;
  }
}
