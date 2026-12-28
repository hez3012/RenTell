import '../models/property.dart';
import '../models/room.dart';

abstract class PropertyRepository {
  Future<List<Property>> getProperties(String ownerId);

  Future<List<Room>> getRooms(String propertyId);

  Future<Property> createProperty({
    required String ownerId,
    required String name,
    required String address,
    String? description,
  });

  Future<Room> createRoom({
    required String propertyId,
    required String label,
    String? description,
  });
}
