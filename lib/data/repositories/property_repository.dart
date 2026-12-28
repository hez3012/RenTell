import '../models/property.dart';
import '../models/room.dart';

abstract class PropertyRepository {
  Future<List<Property>> getProperties(String ownerId);

  Future<List<Room>> getRooms(String propertyId);
}
