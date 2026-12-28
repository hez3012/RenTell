import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/room_condition.dart';
import '../repository_exception.dart';
import '../room_condition_repository.dart';
import 'supabase_mappers.dart';

class SupabaseRoomConditionRepository implements RoomConditionRepository {
  SupabaseRoomConditionRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (error) {
      throw RepositoryException(error.message);
    }
  }

  Future<RoomConditionRecord> _recordById(String recordId) async {
    final Map<String, dynamic>? row = mapOrNull(
      await _client
          .from('room_condition_record_details')
          .select()
          .eq('id', recordId)
          .maybeSingle(),
    );
    if (row == null) {
      throw const RepositoryException(
        'Room condition record no longer exists.',
      );
    }
    return roomConditionRecordFromMap(row);
  }

  @override
  Future<RoomConditionRecord?> getInitialRecordForGroup(String groupId) {
    return _guard(() async {
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('room_condition_record_details')
            .select()
            .eq('occupancy_group_id', groupId)
            .order('created_at', ascending: true)
            .limit(1)
            .maybeSingle(),
      );
      return row == null ? null : roomConditionRecordFromMap(row);
    });
  }

  @override
  Future<List<RoomConditionRecord>> getRecordsForOwner(String ownerId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('room_condition_record_details')
          .select()
          .order('created_at', ascending: false);
      return listOfMaps(raw).map(roomConditionRecordFromMap).toList();
    });
  }

  @override
  Future<RoomConditionRecord?> getRecordById(String recordId) {
    return _guard(() async {
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('room_condition_record_details')
            .select()
            .eq('id', recordId)
            .maybeSingle(),
      );
      return row == null ? null : roomConditionRecordFromMap(row);
    });
  }

  @override
  Future<List<RoomConditionItem>> getItemsForRecord(String recordId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('room_condition_items')
          .select()
          .eq('record_id', recordId)
          .order('sort_order', ascending: true);
      return listOfMaps(raw).map(roomConditionItemFromMap).toList();
    });
  }

  @override
  Future<RoomConditionRecord> saveRecord({
    String? recordId,
    required String groupId,
    String? generalNotes,
    required List<RoomConditionItem> items,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'save_room_condition_draft',
        params: <String, dynamic>{
          'p_record_id': recordId,
          'p_group_id': groupId,
          'p_general_notes': generalNotes,
          'p_items': items
              .map(
                (RoomConditionItem item) => <String, dynamic>{
                  'item_name': item.itemName,
                  'condition': item.condition.name,
                  'notes': item.notes,
                },
              )
              .toList(),
        },
      );
      final String id = (recordId ?? mapOf(raw)['id']) as String;
      return _recordById(id);
    });
  }

  @override
  Future<RoomConditionRecord> publishRecord(String recordId) {
    return _guard(() async {
      await _client.rpc(
        'publish_room_condition',
        params: <String, dynamic>{'p_record_id': recordId},
      );
      return _recordById(recordId);
    });
  }

  @override
  Future<RoomConditionRecord> acknowledgeRecord({
    required String recordId,
    required String tenantProfileId,
    String? note,
  }) {
    return _guard(() async {
      await _client.rpc(
        'acknowledge_room_condition',
        params: <String, dynamic>{'p_record_id': recordId, 'p_note': note},
      );
      return _recordById(recordId);
    });
  }
}
