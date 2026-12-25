class CompanyArea {
  const CompanyArea({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radiusKm,
    this.zoneCode,
    this.description,
    this.address,
  });

  final String id;
  final String name;
  final String? zoneCode;

  final double latitude;
  final double longitude;
  final double radiusKm;

  final String? description;
  final String? address;
}
