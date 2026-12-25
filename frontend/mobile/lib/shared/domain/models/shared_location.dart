import 'package:equatable/equatable.dart';

/// Mirrors the backend `LocationView`.
class SharedLocation extends Equatable {
  const SharedLocation({
    required this.areaId,
    required this.areaName,
    required this.latitude,
    required this.longitude,
    this.addressText,
  });

  final String areaId;
  final String areaName;
  final double latitude;
  final double longitude;
  final String? addressText;

  SharedLocation copyWith({
    String? areaId,
    String? areaName,
    double? latitude,
    double? longitude,
    Object? addressText = _unchanged,
  }) {
    return SharedLocation(
      areaId: areaId ?? this.areaId,
      areaName: areaName ?? this.areaName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      addressText: identical(addressText, _unchanged)
          ? this.addressText
          : addressText as String?,
    );
  }

  @override
  List<Object?> get props => [
    areaId,
    areaName,
    latitude,
    longitude,
    addressText,
  ];

  static const Object _unchanged = Object();
}
