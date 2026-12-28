import '../../models/occupancy_group.dart';
import '../../models/property.dart';
import '../../models/room.dart';
import '../property_repository.dart';
import '../repository_exception.dart';
import 'mock_database.dart';

class MockPropertyRepository implements PropertyRepository {
  MockPropertyRepository(this._db);

  final MockDatabase _db;

  Future<void> _delay([int milliseconds = 250]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  @override
  Future<List<Property>> getProperties(
    String ownerId, {
    bool includeArchived = false,
  }) async {
    return _db.properties
        .where(
          (Property p) =>
              p.ownerId == ownerId && (includeArchived || p.isActive),
        )
        .toList();
  }

  @override
  Future<Property?> getProperty(String propertyId) async {
    for (final Property property in _db.properties) {
      if (property.id == propertyId) return property;
    }
    return null;
  }

  @override
  Future<Property> createProperty({
    required String ownerId,
    required String name,
    required String address,
    String? description,
  }) async {
    await _delay(300);
    final String trimmedName = name.trim();
    final String trimmedAddress = address.trim();
    if (trimmedName.isEmpty) {
      throw const RepositoryException('Property name is required.');
    }
    if (trimmedAddress.isEmpty) {
      throw const RepositoryException('Address is required.');
    }
    final Property property = Property(
      id: 'p-${DateTime.now().microsecondsSinceEpoch}',
      ownerId: ownerId,
      name: trimmedName,
      address: trimmedAddress,
      description: _cleanOptional(description),
    );
    _db.properties.add(property);
    return property;
  }

  @override
  Future<Property> updateProperty(Property property) async {
    await _delay(250);
    final int index = _db.properties.indexWhere(
      (Property p) => p.id == property.id,
    );
    if (index == -1) {
      throw const RepositoryException('Property no longer exists.');
    }
    final Property existing = _db.properties[index];
    if (existing.status == PropertyStatus.archived) {
      throw const RepositoryException(
        'Archived properties are read-only. Restore it first.',
      );
    }
    final String trimmedName = property.name.trim();
    final String trimmedAddress = property.address.trim();
    if (trimmedName.isEmpty) {
      throw const RepositoryException('Property name is required.');
    }
    if (trimmedAddress.isEmpty) {
      throw const RepositoryException('Address is required.');
    }
    final Property updated = Property(
      id: existing.id,
      ownerId: existing.ownerId,
      name: trimmedName,
      address: trimmedAddress,
      description: _cleanOptional(property.description),
      status: existing.status,
    );
    _db.properties[index] = updated;
    return updated;
  }

  @override
  Future<void> archiveProperty(String propertyId) async {
    await _delay(250);
    final int index = _db.properties.indexWhere(
      (Property p) => p.id == propertyId,
    );
    if (index == -1) {
      throw const RepositoryException('Property no longer exists.');
    }
    final Property property = _db.properties[index];
    final List<String> roomIds = _db.rooms
        .where((Room r) => r.propertyId == propertyId)
        .map((Room r) => r.id)
        .toList();
    final bool hasBusyRoom = _db.groups.any(
      (OccupancyGroup g) =>
          roomIds.contains(g.roomId) &&
          (g.status == OccupancyStatus.setup ||
              g.status == OccupancyStatus.active),
    );
    if (hasBusyRoom) {
      throw const RepositoryException(
        'Archive is only allowed when all rooms have no active or setup occupancy groups.',
      );
    }
    _db.properties[index] = property.copyWith(status: PropertyStatus.archived);
  }

  @override
  Future<void> restoreProperty(String propertyId) async {
    await _delay(250);
    final int index = _db.properties.indexWhere(
      (Property p) => p.id == propertyId,
    );
    if (index == -1) {
      throw const RepositoryException('Property no longer exists.');
    }
    _db.properties[index] = _db.properties[index].copyWith(
      status: PropertyStatus.active,
    );
  }

  @override
  Future<void> deleteEmptyProperty(String propertyId) async {
    await _delay(250);
    final int index = _db.properties.indexWhere(
      (Property p) => p.id == propertyId,
    );
    if (index == -1) {
      throw const RepositoryException('Property no longer exists.');
    }
    final bool hasRooms = _db.rooms.any((Room r) => r.propertyId == propertyId);
    if (hasRooms) {
      throw const RepositoryException(
        'Only an empty property (zero rooms) can be deleted. Archive it instead.',
      );
    }
    _db.properties.removeAt(index);
  }

  @override
  Future<List<Room>> getRooms(
    String propertyId, {
    bool includeArchived = false,
  }) async {
    return _db.rooms
        .where(
          (Room r) =>
              r.propertyId == propertyId && (includeArchived || !r.archived),
        )
        .toList();
  }

  @override
  Future<Room?> getRoom(String roomId) async {
    for (final Room room in _db.rooms) {
      if (room.id == roomId) return room;
    }
    return null;
  }

  @override
  Future<Room> createRoom({
    required String propertyId,
    required String label,
    String? description,
  }) async {
    await _delay(300);
    final Property? property = await getProperty(propertyId);
    if (property == null) {
      throw const RepositoryException('Property no longer exists.');
    }
    if (property.status == PropertyStatus.archived) {
      throw const RepositoryException(
        'Archived properties are read-only. Restore it first.',
      );
    }
    final String trimmedLabel = label.trim();
    if (trimmedLabel.isEmpty) {
      throw const RepositoryException('Room label is required.');
    }
    final bool duplicate = _db.rooms.any(
      (Room r) =>
          r.propertyId == propertyId &&
          r.label.toLowerCase() == trimmedLabel.toLowerCase(),
    );
    if (duplicate) {
      throw RepositoryException(
        'A room named "$trimmedLabel" already exists in this property.',
      );
    }
    final Room room = Room(
      id: 'r-${DateTime.now().microsecondsSinceEpoch}',
      propertyId: propertyId,
      label: trimmedLabel,
      description: _cleanOptional(description),
      availability: RoomAvailability.vacant,
    );
    _db.rooms.add(room);
    return room;
  }

  @override
  Future<Room> updateRoom(
    Room room, {
    required String label,
    String? description,
  }) async {
    await _delay(250);
    final int index = _db.rooms.indexWhere((Room r) => r.id == room.id);
    if (index == -1) {
      throw const RepositoryException('Room no longer exists.');
    }
    final Room existing = _db.rooms[index];
    final Property? property = await getProperty(existing.propertyId);
    if (property == null || property.status == PropertyStatus.archived) {
      throw const RepositoryException(
        'Rooms of archived properties are read-only.',
      );
    }
    final String trimmedLabel = label.trim();
    if (trimmedLabel.isEmpty) {
      throw const RepositoryException('Room label is required.');
    }
    final bool duplicate = _db.rooms.any(
      (Room r) =>
          r.id != existing.id &&
          r.propertyId == existing.propertyId &&
          r.label.toLowerCase() == trimmedLabel.toLowerCase(),
    );
    if (duplicate) {
      throw RepositoryException(
        'A room named "$trimmedLabel" already exists in this property.',
      );
    }
    final Room updated = Room(
      id: existing.id,
      propertyId: existing.propertyId,
      label: trimmedLabel,
      description: _cleanOptional(description),
      availability: existing.availability,
      archived: existing.archived,
    );
    _db.rooms[index] = updated;
    return updated;
  }

  @override
  Future<void> archiveRoom(String roomId) async {
    await _delay(250);
    final int index = _db.rooms.indexWhere((Room r) => r.id == roomId);
    if (index == -1) {
      throw const RepositoryException('Room no longer exists.');
    }
    final Room room = _db.rooms[index];
    if (room.archived) return;
    final bool hasGroup = _db.groups.any(
      (OccupancyGroup g) =>
          g.roomId == roomId &&
          (g.status == OccupancyStatus.setup ||
              g.status == OccupancyStatus.active),
    );
    if (hasGroup) {
      throw const RepositoryException(
        'Only vacant rooms (no active or setup occupancy group) can be archived.',
      );
    }
    _db.rooms[index] = Room(
      id: room.id,
      propertyId: room.propertyId,
      label: room.label,
      description: room.description,
      availability: room.availability,
      archived: true,
    );
  }

  @override
  Future<void> restoreRoom(String roomId) async {
    await _delay(250);
    final int index = _db.rooms.indexWhere((Room r) => r.id == roomId);
    if (index == -1) {
      throw const RepositoryException('Room no longer exists.');
    }
    final Room room = _db.rooms[index];
    final Property? property = await getProperty(room.propertyId);
    if (property == null || property.status == PropertyStatus.archived) {
      throw const RepositoryException(
        'Restore the property first before restoring its rooms.',
      );
    }
    _db.rooms[index] = Room(
      id: room.id,
      propertyId: room.propertyId,
      label: room.label,
      description: room.description,
      availability: room.availability,
      archived: false,
    );
  }

  @override
  Future<void> deleteEmptyRoom(String roomId) async {
    await _delay(250);
    final int index = _db.rooms.indexWhere((Room r) => r.id == roomId);
    if (index == -1) {
      throw const RepositoryException('Room no longer exists.');
    }
    final bool hasHistory = _db.groups.any(
      (OccupancyGroup g) => g.roomId == roomId,
    );
    if (hasHistory) {
      throw const RepositoryException(
        'Rooms with occupancy history cannot be deleted. Archive the room instead.',
      );
    }
    _db.rooms.removeAt(index);
  }

  String? _cleanOptional(String? value) {
    final String trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
