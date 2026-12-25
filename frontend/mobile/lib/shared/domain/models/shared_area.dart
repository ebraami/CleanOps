import 'package:equatable/equatable.dart';

const _unchangedZoneCode = Object();
const _unchangedDescription = Object();

/// Mirrors the backend `AreaResponse`.
class SharedArea extends Equatable {
  const SharedArea({
    required this.id,
    required this.companyId,
    required this.teamId,
    required this.name,
    required this.centerLatitude,
    required this.centerLongitude,
    required this.coverageRadiusKm,
    required this.active,
    this.zoneCode,
    this.description,
  });

  final String id;
  final String companyId;
  final String teamId;
  final String name;
  final String? zoneCode;
  final double centerLatitude;
  final double centerLongitude;
  final double coverageRadiusKm;
  final String? description;
  final bool active;

  SharedArea copyWith({
    String? id,
    String? companyId,
    String? teamId,
    String? name,
    Object? zoneCode = _unchangedZoneCode,
    double? centerLatitude,
    double? centerLongitude,
    double? coverageRadiusKm,
    Object? description = _unchangedDescription,
    bool? active,
  }) {
    return SharedArea(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      teamId: teamId ?? this.teamId,
      name: name ?? this.name,
      zoneCode: identical(zoneCode, _unchangedZoneCode)
          ? this.zoneCode
          : zoneCode as String?,
      centerLatitude: centerLatitude ?? this.centerLatitude,
      centerLongitude: centerLongitude ?? this.centerLongitude,
      coverageRadiusKm: coverageRadiusKm ?? this.coverageRadiusKm,
      description: identical(description, _unchangedDescription)
          ? this.description
          : description as String?,
      active: active ?? this.active,
    );
  }

  @override
  List<Object?> get props => [
    id,
    companyId,
    teamId,
    name,
    zoneCode,
    centerLatitude,
    centerLongitude,
    coverageRadiusKm,
    description,
    active,
  ];
}
