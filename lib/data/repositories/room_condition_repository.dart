import '../models/room_condition.dart';

abstract class RoomConditionRepository {
  Future<RoomConditionRecord?> getInitialRecordForGroup(String groupId);
}
