import '../models/property.dart';
import '../models/room.dart';

abstract class PropertyRepository {
  Future<List<Property>> getProperties(
    String ownerId, {
    bool includeArchived = false,
  });

  Future<Property?> getProperty(String propertyId);

  Future<Property> createProperty({
    required String ownerId,
    required String name,
    required String address,
    String? description,
  });

  Future<Property> updateProperty(Property property);

  Future<void> archiveProperty(String propertyId);

  Future<void> restoreProperty(String propertyId);

  Future<void> deleteEmptyProperty(String propertyId);

  Future<List<Room>> getRooms(
    String propertyId, {
    bool includeArchived = false,
  });

  Future<Room?> getRoom(String roomId);

  Future<Room> createRoom({
    required String propertyId,
    required String label,
    String? description,
  });

  Future<Room> updateRoom(
    Room room, {
    required String label,
    String? description,
  });

  Future<void> archiveRoom(String roomId);

  Future<void> restoreRoom(String roomId);

  Future<void> deleteEmptyRoom(String roomId);
}
