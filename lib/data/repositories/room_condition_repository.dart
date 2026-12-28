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

  /// Designated Tenant acknowledges a published record. [tenantProfileId]
  /// must belong to an active Designated Tenant of the record's group.
  Future<RoomConditionRecord> acknowledgeRecord({
    required String recordId,
    required String tenantProfileId,
    String? note,
  });
}
