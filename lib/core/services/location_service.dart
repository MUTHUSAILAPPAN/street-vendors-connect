import 'dart:math' as math;

class AppLocation {
  const AppLocation({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

class LocationService {
  const LocationService();

  bool get isConfigured => false;

  Future<AppLocation> getCurrentLocation() async {
    // Fallback mock location for Bengaluru center until geolocator integration.
    return const AppLocation(latitude: 12.9349, longitude: 77.6102);
  }

  double distanceKm({
    required AppLocation from,
    required AppLocation to,
  }) {
    const earthRadiusKm = 6371.0;
    final dLat = _toRadians(to.latitude - from.latitude);
    final dLon = _toRadians(to.longitude - from.longitude);

    final lat1 = _toRadians(from.latitude);
    final lat2 = _toRadians(to.latitude);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadiusKm * c;
  }

  double _toRadians(double degrees) => degrees * math.pi / 180;
}
