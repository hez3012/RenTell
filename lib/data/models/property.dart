enum PropertyStatus { active, archived }

class Property {
  const Property({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.address,
    this.description,
    this.status = PropertyStatus.active,
  });

  final String id;
  final String ownerId;
  final String name;
  final String address;
  final String? description;
  final PropertyStatus status;

  bool get isActive => status == PropertyStatus.active;

  Property copyWith({
    String? name,
    String? address,
    String? description,
    PropertyStatus? status,
  }) {
    return Property(
      id: id,
      ownerId: ownerId,
      name: name ?? this.name,
      address: address ?? this.address,
      description: description ?? this.description,
      status: status ?? this.status,
    );
  }
}
