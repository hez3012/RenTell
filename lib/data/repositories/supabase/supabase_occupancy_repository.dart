import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/enrollment_request.dart';
import '../../models/invitation.dart';
import '../../models/move_out_request.dart';
import '../../models/occupancy_group.dart';
import '../../models/occupancy_member.dart';
import '../occupancy_repository.dart';
import '../repository_exception.dart';
import 'supabase_mappers.dart';

class SupabaseOccupancyRepository implements OccupancyRepository {
  SupabaseOccupancyRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (error) {
      throw RepositoryException(error.message);
    }
  }

  Future<OccupancyGroup> _groupById(String groupId) async {
    final Map<String, dynamic>? row = mapOrNull(
      await _client
          .from('occupancy_group_summaries')
          .select()
          .eq('id', groupId)
          .maybeSingle(),
    );
    if (row == null) {
      throw const RepositoryException('Occupancy group no longer exists.');
    }
    return occupancyGroupFromMap(row);
  }

  @override
  Future<List<OccupancyGroup>> getGroupsForOwner(String ownerId) {
    return _guard(() async {
      final dynamic propertiesRaw = await _client
          .from('properties')
          .select('id')
          .eq('owner_id', ownerId);
      final List<String> propertyIds = listOfMaps(propertiesRaw)
          .map((Map<String, dynamic> p) => p['id'] as String)
          .toList();
      if (propertyIds.isEmpty) return const <OccupancyGroup>[];
      final dynamic raw = await _client
          .from('occupancy_group_summaries')
          .select()
          .inFilter('property_id', propertyIds)
          .order('created_at', ascending: true);
      return listOfMaps(raw).map(occupancyGroupFromMap).toList();
    });
  }

  @override
  Future<OccupancyGroup?> getGroupById(String groupId) {
    return _guard(() async {
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('occupancy_group_summaries')
            .select()
            .eq('id', groupId)
            .maybeSingle(),
      );
      return row == null ? null : occupancyGroupFromMap(row);
    });
  }

  @override
  Future<OccupancyGroup?> getGroupForRoom(String roomId) {
    return _guard(() async {
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('occupancy_group_summaries')
            .select()
            .eq('room_id', roomId)
            .inFilter('status', <String>['setup', 'active'])
            .limit(1)
            .maybeSingle(),
      );
      return row == null ? null : occupancyGroupFromMap(row);
    });
  }

  @override
  Future<OccupancyGroup?> getActiveGroupForTenant(String tenantId) {
    return _guard(() async {
      final Map<String, dynamic>? membership = mapOrNull(
        await _client
            .from('occupancy_members')
            .select('occupancy_group_id')
            .eq('tenant_profile_id', tenantId)
            .filter('left_at', 'is', null)
            .order('joined_at', ascending: false)
            .limit(1)
            .maybeSingle(),
      );
      if (membership == null) return null;
      final String? groupId = stringOrNull(membership['occupancy_group_id']);
      if (groupId == null) return null;
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('occupancy_group_summaries')
            .select()
            .eq('id', groupId)
            .eq('status', 'active')
            .maybeSingle(),
      );
      return row == null ? null : occupancyGroupFromMap(row);
    });
  }

  @override
  Future<List<OccupancyMember>> getMembersForGroup(String groupId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('occupancy_members')
          .select('*, profiles(display_name)')
          .eq('occupancy_group_id', groupId)
          .order('joined_at', ascending: true);
      return listOfMaps(raw).map(memberFromMap).toList();
    });
  }

  @override
  Future<OccupancyGroup> createOccupancyGroup({
    required String roomId,
    required String groupName,
    required int monthlyRentCentavos,
    required int dueDay,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'create_occupancy_group',
        params: <String, dynamic>{
          'p_room_id': roomId,
          'p_group_name': groupName,
          'p_monthly_rent_centavos': monthlyRentCentavos,
          'p_due_day': dueDay,
        },
      );
      return _groupById(mapOf(raw)['id'] as String);
    });
  }

  @override
  Future<void> cancelGroupSetup(String groupId) {
    return _guard(() async {
      await _client.rpc(
        'cancel_group_setup',
        params: <String, dynamic>{'p_group_id': groupId},
      );
    });
  }

  @override
  Future<void> closeOccupancyGroup(String groupId) {
    return _guard(() async {
      await _client.rpc(
        'close_occupancy_group',
        params: <String, dynamic>{'p_group_id': groupId},
      );
    });
  }

  @override
  Future<List<Invitation>> getInvitationsForGroup(String groupId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('invitations')
          .select()
          .eq('group_id', groupId)
          .order('created_at', ascending: false);
      return listOfMaps(raw).map(invitationFromMap).toList();
    });
  }

  @override
  Future<Invitation> generateInvitation(String groupId) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'generate_invitation',
        params: <String, dynamic>{'p_group_id': groupId},
      );
      return invitationFromMap(mapOf(raw));
    });
  }

  @override
  Future<void> revokeInvitation(String invitationId) {
    return _guard(() async {
      await _client.rpc(
        'revoke_invitation',
        params: <String, dynamic>{'p_invitation_id': invitationId},
      );
    });
  }

  @override
  Future<List<EnrollmentRequest>> getEnrollmentRequestsForGroup(
    String groupId,
  ) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('enrollment_request_summaries')
          .select()
          .eq('group_id', groupId)
          .order('created_at', ascending: false);
      return listOfMaps(raw).map(enrollmentRequestFromMap).toList();
    });
  }

  @override
  Future<void> reviewEnrollmentRequest(
    String requestId, {
    required bool accept,
  }) {
    return _guard(() async {
      await _client.rpc(
        'review_enrollment_request',
        params: <String, dynamic>{
          'p_request_id': requestId,
          'p_accept': accept,
        },
      );
    });
  }

  Future<void> _expirePending() async {
    await _client.rpc('expire_pending_move_out_requests');
  }

  Future<MoveOutRequest> _moveOutById(String requestId) async {
    final Map<String, dynamic>? row = mapOrNull(
      await _client
          .from('move_out_request_details')
          .select()
          .eq('id', requestId)
          .maybeSingle(),
    );
    if (row == null) {
      throw const RepositoryException('Move-out request no longer exists.');
    }
    return moveOutRequestFromMap(row);
  }

  @override
  Future<List<MoveOutRequest>> getMoveOutRequestsForOwner(String ownerId) {
    return _guard(() async {
      await _expirePending();
      final dynamic raw = await _client
          .from('move_out_request_details')
          .select()
          .order('requested_departure_at', ascending: true);
      return listOfMaps(raw).map(moveOutRequestFromMap).toList();
    });
  }

  @override
  Future<List<MoveOutRequest>> getMoveOutRequestsForGroup(String groupId) {
    return _guard(() async {
      await _expirePending();
      final dynamic raw = await _client
          .from('move_out_request_details')
          .select()
          .eq('occupancy_group_id', groupId)
          .order('requested_departure_at', ascending: true);
      return listOfMaps(raw).map(moveOutRequestFromMap).toList();
    });
  }

  @override
  Future<MoveOutRequest?> getMoveOutRequestById(String requestId) {
    return _guard(() async {
      await _expirePending();
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('move_out_request_details')
            .select()
            .eq('id', requestId)
            .maybeSingle(),
      );
      return row == null ? null : moveOutRequestFromMap(row);
    });
  }

  @override
  Future<MoveOutRequest> reviewMoveOutRequest(
    String requestId, {
    required bool approve,
    DateTime? approvedDepartureAt,
    String? rejectionReason,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'review_move_out_request',
        params: <String, dynamic>{
          'p_request_id': requestId,
          'p_approve': approve,
          'p_approved_departure_at': approvedDepartureAt
              ?.toUtc()
              .toIso8601String(),
          'p_rejection_reason': rejectionReason,
        },
      );
      return _moveOutById(mapOf(raw)['id'] as String);
    });
  }

  @override
  Future<MoveOutRequest> cancelApprovedMoveOut(
    String requestId, {
    required String reason,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'cancel_approved_move_out',
        params: <String, dynamic>{
          'p_request_id': requestId,
          'p_reason': reason,
        },
      );
      return _moveOutById(mapOf(raw)['id'] as String);
    });
  }

  @override
  Future<void> removeMember(String memberId) {
    return _guard(() async {
      await _client.rpc(
        'remove_member',
        params: <String, dynamic>{'p_member_id': memberId},
      );
    });
  }

  @override
  Future<void> replaceDesignatedTenant({
    required String groupId,
    required String leavingMemberId,
    required String newDesignatedMemberId,
  }) {
    return _guard(() async {
      await _client.rpc(
        'replace_designated_tenant',
        params: <String, dynamic>{
          'p_group_id': groupId,
          'p_leaving_member_id': leavingMemberId,
          'p_new_designated_member_id': newDesignatedMemberId,
        },
      );
    });
  }

  @override
  Future<List<MoveOutRequest>> getMoveOutRequestsForTenant({
    required String groupId,
    required String tenantProfileId,
  }) {
    return _guard(() async {
      await _expirePending();
      final dynamic raw = await _client
          .from('move_out_request_details')
          .select()
          .eq('occupancy_group_id', groupId)
          .eq('tenant_profile_id', tenantProfileId)
          .order('requested_departure_at', ascending: false);
      return listOfMaps(raw).map(moveOutRequestFromMap).toList();
    });
  }

  @override
  Future<MoveOutRequest> submitMoveOutRequest({
    required String groupId,
    required String tenantProfileId,
    required DateTime requestedDepartureAt,
    String? reasonOption,
    String? otherReason,
    String? message,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'submit_move_out_request',
        params: <String, dynamic>{
          'p_group_id': groupId,
          'p_requested_departure_at': requestedDepartureAt
              .toUtc()
              .toIso8601String(),
          'p_reason_option': moveOutReasonCodeFromLabel(reasonOption),
          'p_other_reason': otherReason,
          'p_message_to_owner': message,
        },
      );
      return _moveOutById(mapOf(raw)['id'] as String);
    });
  }

  @override
  Future<MoveOutRequest> withdrawMoveOutRequest(
    String requestId, {
    required String tenantProfileId,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'withdraw_move_out_request',
        params: <String, dynamic>{'p_request_id': requestId},
      );
      return _moveOutById(mapOf(raw)['id'] as String);
    });
  }

  @override
  Future<MoveOutRequest> acknowledgeMoveOutSchedule(
    String requestId, {
    required String tenantProfileId,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'acknowledge_move_out_schedule',
        params: <String, dynamic>{'p_request_id': requestId},
      );
      return _moveOutById(mapOf(raw)['id'] as String);
    });
  }

  @override
  Future<List<MoveOutHistoryEntry>> getMoveOutHistoryForRequest(
    String requestId,
  ) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('move_out_history_details')
          .select()
          .eq('request_id', requestId)
          .order('created_at', ascending: true);
      return listOfMaps(raw).map(moveOutHistoryFromMap).toList();
    });
  }
}
