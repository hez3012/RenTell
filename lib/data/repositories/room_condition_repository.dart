import '../models/room_condition.dart';

abstract class RoomConditionRepository {
  Future<RoomConditionRecord?> getInitialRecordForGroup(String groupId);

  Future<List<RoomConditionRecord>> getRecordsForOwner(String ownerId);

  Future<RoomConditionRecord?> getRecordById(String recordId);

  Future<List<RoomConditionItem>> getItemsForRecord(String recordId);

  Future<RoomConditionRecord> saveRecord({
    String? recordId,
    required String groupId,
    String? generalNotes,
    required List<RoomConditionItem> items,
  });

  Future<RoomConditionRecord> publishRecord(String recordId);
}
