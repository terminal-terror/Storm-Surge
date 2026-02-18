class Property {
  final String id;
  final String ownerId;
  final String name;
  final String address;
  final String? unit;
  final double lat;
  final double lng;
  final DateTime createdAt;

  Property({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.address,
    this.unit,
    required this.lat,
    required this.lng,
    required this.createdAt,
  });

  factory Property.fromMap(Map<String, dynamic> map) {
    return Property(
      id: map['id'],
      ownerId: map['homeowner_id'],
      name: map['name'],
      address: map['address'],
      unit: map['unit'],
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      createdAt: DateTime.parse(map['created_at']),
    );
  }
}
