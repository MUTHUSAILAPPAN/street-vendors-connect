import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RoutePathResult {
  const RoutePathResult({
    required this.pathPoints,
    required this.routeSummary,
    required this.distanceKm,
    required this.durationMinutes,
  });

  final List<LatLng> pathPoints;
  final List<String> routeSummary;
  final double distanceKm;
  final double durationMinutes;
}

class RoutePathService {
  static const _host = 'router.project-osrm.org';

  Future<RoutePathResult> buildRoute({
    required List<LatLng> stops,
    required String vehicleType,
  }) async {
    if (stops.length < 2) {
      return const RoutePathResult(
        pathPoints: <LatLng>[],
        routeSummary: <String>[],
        distanceKm: 0,
        durationMinutes: 0,
      );
    }

    final profile = _routingProfile(vehicleType);
    final coordinates = stops
        .map((point) => '${point.longitude.toStringAsFixed(6)},${point.latitude.toStringAsFixed(6)}')
        .join(';');

    final uri = Uri.https(_host, '/route/v1/$profile/$coordinates', {
      'overview': 'full',
      'geometries': 'geojson',
      'steps': 'true',
      'alternatives': 'false',
    });

    final response = await http.get(uri, headers: const {
      'User-Agent': 'street_vendors_connect/1.0 (routing)',
      'Accept': 'application/json',
    });

    if (response.statusCode != 200) {
      throw Exception('Route fetch failed (${response.statusCode})');
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final routes = (payload['routes'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    if (routes.isEmpty) {
      return const RoutePathResult(
        pathPoints: <LatLng>[],
        routeSummary: <String>[],
        distanceKm: 0,
        durationMinutes: 0,
      );
    }

    final primary = routes.first;
    final geometry = (primary['geometry'] as Map?)?.cast<String, dynamic>() ?? const {};
    final coordinatesPayload = (geometry['coordinates'] as List?) ?? const [];

    final pathPoints = coordinatesPayload
        .whereType<List>()
        .map((coordinate) {
          if (coordinate.length < 2) {
            return null;
          }
          final lon = (coordinate[0] as num?)?.toDouble();
          final lat = (coordinate[1] as num?)?.toDouble();
          if (lat == null || lon == null) {
            return null;
          }
          return LatLng(lat, lon);
        })
        .whereType<LatLng>()
        .toList();

    final legs = (primary['legs'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final summary = <String>[];

    for (final leg in legs) {
      final steps = (leg['steps'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
      for (final step in steps) {
        final name = (step['name'] as String?)?.trim() ?? '';
        if (name.isNotEmpty && (summary.isEmpty || summary.last != name)) {
          summary.add(name);
        }
      }
    }

    if (summary.isEmpty) {
      summary.add('Continue on selected route');
    }

    final distanceMeters = (primary['distance'] as num?)?.toDouble() ?? 0;
    final durationSeconds = (primary['duration'] as num?)?.toDouble() ?? 0;

    return RoutePathResult(
      pathPoints: pathPoints,
      routeSummary: summary,
      distanceKm: distanceMeters / 1000,
      durationMinutes: durationSeconds / 60,
    );
  }

  String _routingProfile(String vehicleType) {
    final normalized = vehicleType.trim().toLowerCase();
    if (normalized.contains('walk')) {
      return 'walking';
    }
    if (normalized.contains('cycle') || normalized.contains('bike')) {
      return 'cycling';
    }
    return 'driving';
  }
}
