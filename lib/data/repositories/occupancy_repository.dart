import '../models/move_out_request.dart';
import '../models/occupancy_group.dart';

abstract class OccupancyRepository {
  Future<List<OccupancyGroup>> getGroupsForOwner(String ownerId);

  Future<OccupancyGroup?> getGroupForRoom(String roomId);

  Future<OccupancyGroup?> getActiveGroupForTenant(String tenantId);

  Future<List<MoveOutRequest>> getMoveOutRequestsForOwner(String ownerId);

  Future<List<MoveOutRequest>> getMoveOutRequestsForGroup(String groupId);
}
