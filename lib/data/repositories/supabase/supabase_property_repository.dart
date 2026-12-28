import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/property.dart';
import '../../models/room.dart';
import '../property_repository.dart';
import '../repository_exception.dart';
import 'supabase_mappers.dart';

class SupabasePropertyRepository implements PropertyRepository {
  SupabasePropertyRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (error) {
      throw RepositoryException(error.message);
    }
  }

  @override
  Future<List<Property>> getProperties(
    String ownerId, {
    bool includeArchived = false,
  }) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('properties')
          .select()
          .eq('owner_id', ownerId)
          .order('created_at', ascending: true);
      return listOfMaps(raw)
          .map(propertyFromMap)
          .where((Property p) => includeArchived || p.isActive)
          .toList();
    });
  }

  @override
  Future<Property?> getProperty(String propertyId) {
    return _guard(() async {
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('properties')
            .select()
            .eq('id', propertyId)
            .maybeSingle(),
      );
      return row == null ? null : propertyFromMap(row);
    });
  }

  @override
  Future<Property> createProperty({
    required String ownerId,
    required String name,
    required String address,
    String? description,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'create_property',
        params: <String, dynamic>{
          'p_name': name,
          'p_address': address,
          'p_description': description,
        },
      );
      return propertyFromMap(mapOf(raw));
    });
  }

  @override
  Future<Property> updateProperty(Property property) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'update_property',
        params: <String, dynamic>{
          'p_property_id': property.id,
          'p_name': property.name,
          'p_address': property.address,
          'p_description': property.description,
        },
      );
      return propertyFromMap(mapOf(raw));
    });
  }

  @override
  Future<void> archiveProperty(String propertyId) {
    return _guard(() async {
      await _client.rpc(
        'archive_property',
        params: <String, dynamic>{'p_property_id': propertyId},
      );
    });
  }

  @override
  Future<void> restoreProperty(String propertyId) {
    return _guard(() async {
      await _client.rpc(
        'restore_property',
        params: <String, dynamic>{'p_property_id': propertyId},
      );
    });
  }

  @override
  Future<void> deleteEmptyProperty(String propertyId) {
    return _guard(() async {
      await _client.rpc(
        'delete_empty_property',
        params: <String, dynamic>{'p_property_id': propertyId},
      );
    });
  }

  Future<RoomAvailability> _roomAvailability(String roomId) async {
    final Map<String, dynamic>? live = mapOrNull(
      await _client
          .from('occupancy_group_summaries')
          .select('status')
          .eq('room_id', roomId)
          .inFilter('status', <String>['setup', 'active'])
          .limit(1)
          .maybeSingle(),
    );
    if (live == null) return RoomAvailability.vacant;
    return live['status'] == 'active'
        ? RoomAvailability.occupied
        : RoomAvailability.reserved;
  }

  @override
  Future<List<Room>> getRooms(
    String propertyId, {
    bool includeArchived = false,
  }) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('rooms')
          .select()
          .eq('property_id', propertyId)
          .order('created_at', ascending: true);
      final List<Room> rooms = <Room>[];
      for (final Map<String, dynamic> row in listOfMaps(raw)) {
        final bool archived = row['archived_at'] != null;
        if (archived && !includeArchived) continue;
        rooms.add(
          roomFromMap(
            row,
            availability: await _roomAvailability(row['id'] as String),
          ),
        );
      }
      return rooms;
    });
  }

  @override
  Future<Room?> getRoom(String roomId) {
    return _guard(() async {
      final Map<String, dynamic>? row = mapOrNull(
        await _client.from('rooms').select().eq('id', roomId).maybeSingle(),
      );
      if (row == null) return null;
      return roomFromMap(row, availability: await _roomAvailability(roomId));
    });
  }

  @override
  Future<Room> createRoom({
    required String propertyId,
    required String label,
    String? description,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'create_room',
        params: <String, dynamic>{
          'p_property_id': propertyId,
          'p_label': label,
          'p_description': description,
        },
      );
      return roomFromMap(mapOf(raw));
    });
  }

  @override
  Future<Room> updateRoom(
    Room room, {
    required String label,
    String? description,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'update_room',
        params: <String, dynamic>{
          'p_room_id': room.id,
          'p_label': label,
          'p_description': description,
        },
      );
      return roomFromMap(
        mapOf(raw),
        availability: await _roomAvailability(room.id),
      );
    });
  }

  @override
  Future<void> archiveRoom(String roomId) {
    return _guard(() async {
      await _client.rpc(
        'archive_room',
        params: <String, dynamic>{'p_room_id': roomId},
      );
    });
  }

  @override
  Future<void> restoreRoom(String roomId) {
    return _guard(() async {
      await _client.rpc(
        'restore_room',
        params: <String, dynamic>{'p_room_id': roomId},
      );
    });
  }

  @override
  Future<void> deleteEmptyRoom(String roomId) {
    return _guard(() async {
      await _client.rpc(
        'delete_empty_room',
        params: <String, dynamic>{'p_room_id': roomId},
      );
    });
  }
}
