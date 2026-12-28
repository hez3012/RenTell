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
}
