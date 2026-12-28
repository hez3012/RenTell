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
}
