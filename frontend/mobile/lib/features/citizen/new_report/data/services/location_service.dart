import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

enum LocationFailureKind {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeout,
  unavailable,
}

class LocationFailure implements Exception {
  const LocationFailure(this.kind, this.message);

  final LocationFailureKind kind;
  final String message;

  bool get canOpenSettings =>
      kind == LocationFailureKind.serviceDisabled ||
      kind == LocationFailureKind.permissionDeniedForever;

  @override
  String toString() => message;
}

class DeviceLocation {
  const DeviceLocation({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.areaName,
    this.address,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final String? areaName;
  final String? address;
}

abstract class LocationService {
  Future<DeviceLocation> getCurrentLocation();

  Future<({String? areaName, String? address})> reverseGeocode(
    double latitude,
    double longitude,
  );

  Future<void> openSettings(LocationFailureKind kind);
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<DeviceLocation> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationFailure(
        LocationFailureKind.serviceDisabled,
        'Location services (GPS) are turned off. Please enable GPS to locate the waste spot accurately.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationFailure(
        LocationFailureKind.permissionDenied,
        'Location permission was denied. Allow location access so we can pinpoint your exact coordinates.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        LocationFailureKind.permissionDeniedForever,
        'Location permission is permanently denied. Open App Settings to enable precise location.',
      );
    }

    final Position position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (error) {
      final isTimeout = error.toString().toLowerCase().contains('timeout');
      throw LocationFailure(
        isTimeout
            ? LocationFailureKind.timeout
            : LocationFailureKind.unavailable,
        isTimeout
            ? 'GPS signal timed out. Try moving to an open spot and tap Retry GPS.'
            : 'Could not determine your GPS location right now. Please try again.',
      );
    }

    final geo = await reverseGeocode(position.latitude, position.longitude);

    return DeviceLocation(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: position.accuracy.isFinite ? position.accuracy : null,
      areaName: geo.areaName,
      address: geo.address,
    );
  }

  @override
  Future<({String? areaName, String? address})> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    String? areaName;
    String? address;
    try {
      final placemarks = await Geocoding()
          .placemarkFromCoordinates(latitude, longitude)
          .timeout(const Duration(seconds: 6));
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        areaName = _firstNonEmpty([
          place.subLocality,
          place.locality,
          place.subAdministrativeArea,
          place.administrativeArea,
        ]);
        final parts = <String>[
          if (_hasText(place.street)) place.street!.trim(),
          if (_hasText(place.subLocality) &&
              place.subLocality!.trim() != place.street?.trim())
            place.subLocality!.trim(),
          if (_hasText(place.locality) &&
              place.locality!.trim() != place.subLocality?.trim())
            place.locality!.trim(),
        ];
        if (parts.isNotEmpty) {
          address = parts.join(', ');
        }
      }
    } catch (_) {
      // Reverse geocoding is best-effort; raw GPS coordinates are still valid.
    }
    return (areaName: areaName, address: address);
  }

  @override
  Future<void> openSettings(LocationFailureKind kind) async {
    if (kind == LocationFailureKind.serviceDisabled) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  static bool _hasText(String? value) =>
      value != null && value.trim().isNotEmpty;

  static String? _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      if (_hasText(value)) return value!.trim();
    }
    return null;
  }
}
