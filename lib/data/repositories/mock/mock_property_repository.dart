import '../../models/property.dart';
import '../../models/room.dart';
import '../property_repository.dart';
import 'mock_database.dart';

class MockPropertyRepository implements PropertyRepository {
  MockPropertyRepository(this._db);

  final MockDatabase _db;

  @override
  Future<List<Property>> getProperties(String ownerId) async {
    return _db.properties
        .where((Property p) => p.ownerId == ownerId && p.isActive)
        .toList();
  }

  @override
  Future<List<Room>> getRooms(String propertyId) async {
    return _db.rooms
        .where((Room r) => r.propertyId == propertyId && !r.archived)
        .toList();
  }

  @override
  Future<Property> createProperty({
    required String ownerId,
    required String name,
    required String address,
    String? description,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final Property property = Property(
      id: 'p-${DateTime.now().microsecondsSinceEpoch}',
      ownerId: ownerId,
      name: name.trim(),
      address: address.trim(),
      description: (description == null || description.trim().isEmpty)
          ? null
          : description.trim(),
    );
    _db.properties.add(property);
    return property;
  }

  @override
  Future<Room> createRoom({
    required String propertyId,
    required String label,
    String? description,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final Room room = Room(
      id: 'r-${DateTime.now().microsecondsSinceEpoch}',
      propertyId: propertyId,
      label: label.trim(),
      description: (description == null || description.trim().isEmpty)
          ? null
          : description.trim(),
      availability: RoomAvailability.vacant,
    );
    _db.rooms.add(room);
    return room;
  }
}
