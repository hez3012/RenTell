enum RoomAvailability { vacant, reserved, occupied }

extension RoomAvailabilityLabel on RoomAvailability {
  String get label => switch (this) {
    RoomAvailability.vacant => 'Vacant',
    RoomAvailability.reserved => 'Reserved',
    RoomAvailability.occupied => 'Occupied',
  };
}

class Room {
  const Room({
    required this.id,
    required this.propertyId,
    required this.label,
    this.description,
    this.availability = RoomAvailability.vacant,
    this.archived = false,
  });

  final String id;
  final String propertyId;
  final String label;
  final String? description;
  final RoomAvailability availability;
  final bool archived;

  Room copyWith({
    String? label,
    String? description,
    RoomAvailability? availability,
    bool? archived,
  }) {
    return Room(
      id: id,
      propertyId: propertyId,
      label: label ?? this.label,
      description: description ?? this.description,
      availability: availability ?? this.availability,
      archived: archived ?? this.archived,
    );
  }
}
