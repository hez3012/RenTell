import '../models/enrollment_request.dart';
import '../models/invitation.dart';
import '../models/move_out_request.dart';
import '../models/occupancy_group.dart';
import '../models/occupancy_member.dart';

abstract class OccupancyRepository {
  Future<List<OccupancyGroup>> getGroupsForOwner(String ownerId);

  Future<OccupancyGroup?> getGroupById(String groupId);

  Future<OccupancyGroup?> getGroupForRoom(String roomId);

  Future<OccupancyGroup?> getActiveGroupForTenant(String tenantId);

  Future<List<OccupancyMember>> getMembersForGroup(String groupId);

  Future<OccupancyGroup> createOccupancyGroup({
    required String roomId,
    required String groupName,
    required int monthlyRentCentavos,
    required int dueDay,
  });

  Future<void> cancelGroupSetup(String groupId);

  Future<void> closeOccupancyGroup(String groupId);

  Future<List<Invitation>> getInvitationsForGroup(String groupId);

  Future<Invitation> generateInvitation(String groupId);

  Future<void> revokeInvitation(String invitationId);

  Future<List<EnrollmentRequest>> getEnrollmentRequestsForGroup(String groupId);

  Future<void> reviewEnrollmentRequest(
    String requestId, {
    required bool accept,
  });

  Future<List<MoveOutRequest>> getMoveOutRequestsForOwner(String ownerId);

  Future<List<MoveOutRequest>> getMoveOutRequestsForGroup(String groupId);

  Future<MoveOutRequest?> getMoveOutRequestById(String requestId);

  Future<MoveOutRequest> reviewMoveOutRequest(
    String requestId, {
    required bool approve,
    DateTime? approvedDepartureAt,
    String? rejectionReason,
  });

  Future<MoveOutRequest> cancelApprovedMoveOut(
    String requestId, {
    required String reason,
  });

  Future<void> removeMember(String memberId);

  Future<void> replaceDesignatedTenant({
    required String groupId,
    required String leavingMemberId,
    required String newDesignatedMemberId,
  });

  // ---- Tenant move-out requests ----

  Future<List<MoveOutRequest>> getMoveOutRequestsForTenant({
    required String groupId,
    required String tenantProfileId,
  });

  Future<MoveOutRequest> submitMoveOutRequest({
    required String groupId,
    required String tenantProfileId,
    required DateTime requestedDepartureAt,
    String? reasonOption,
    String? otherReason,
    String? message,
  });

  Future<MoveOutRequest> withdrawMoveOutRequest(
    String requestId, {
    required String tenantProfileId,
  });

  Future<MoveOutRequest> acknowledgeMoveOutSchedule(
    String requestId, {
    required String tenantProfileId,
  });

  Future<List<MoveOutHistoryEntry>> getMoveOutHistoryForRequest(
    String requestId,
  );
}
