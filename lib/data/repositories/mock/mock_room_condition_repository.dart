import '../../models/room_condition.dart';
import '../room_condition_repository.dart';
import 'mock_database.dart';

class MockRoomConditionRepository implements RoomConditionRepository {
  MockRoomConditionRepository(this._db);

  final MockDatabase _db;

  @override
  Future<RoomConditionRecord?> getInitialRecordForGroup(String groupId) async {
    for (final RoomConditionRecord record in _db.conditionRecords) {
      if (record.groupId == groupId) return record;
    }
    return null;
  }
}
