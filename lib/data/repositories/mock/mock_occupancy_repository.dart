import '../../models/move_out_request.dart';
import '../../models/occupancy_group.dart';
import '../occupancy_repository.dart';
import 'mock_database.dart';

class MockOccupancyRepository implements OccupancyRepository {
  MockOccupancyRepository(this._db);

  final MockDatabase _db;

  @override
  Future<List<OccupancyGroup>> getGroupsForOwner(String ownerId) async {
    final List<String> ids = _db.groupIdsForOwner(ownerId);
    return _db.groups.where((OccupancyGroup g) => ids.contains(g.id)).toList();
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
    if (tenantId != _db.tenantId) return null;
    for (final OccupancyGroup group in _db.groups) {
      if (group.id == _db.tenantGroupId) return group;
    }
    return null;
  }

  @override
  Future<List<MoveOutRequest>> getMoveOutRequestsForOwner(
    String ownerId,
  ) async {
    final List<String> ids = _db.groupIdsForOwner(ownerId);
    return _db.moveOutRequests
        .where((MoveOutRequest r) => ids.contains(r.groupId))
        .toList();
  }

  @override
  Future<List<MoveOutRequest>> getMoveOutRequestsForGroup(
    String groupId,
  ) async {
    return _db.moveOutRequests
        .where((MoveOutRequest r) => r.groupId == groupId)
        .toList();
  }
}
