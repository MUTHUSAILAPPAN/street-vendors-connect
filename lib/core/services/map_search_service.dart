import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class MapPlaceSuggestion {
  const MapPlaceSuggestion({
    required this.displayName,
    required this.point,
    this.streetName,
    this.area,
    this.pincode,
    this.city,
  });

  final String displayName;
  final LatLng point;
  final String? streetName;
  final String? area;
  final String? pincode;
  final String? city;

  bool get isStreet => (streetName ?? '').trim().isNotEmpty;
}

class ReverseLookupResult {
  const ReverseLookupResult({
    required this.title,
    required this.point,
    this.streetName,
    this.area,
    this.pincode,
    this.address,
  });

  final String title;
  final LatLng point;
  final String? streetName;
  final String? area;
  final String? pincode;
  final String? address;

  bool get isStreet => (streetName ?? '').trim().isNotEmpty;
}

class MapSearchService {
  static const _host = 'nominatim.openstreetmap.org';

  Future<List<MapPlaceSuggestion>> searchPlaces(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      return const [];
    }

    final uri = Uri.https(_host, '/search', {
      'q': trimmed,
      'format': 'jsonv2',
      'addressdetails': '1',
      'limit': '8',
      'dedupe': '1',
    });

    final response = await http.get(uri, headers: _headers());
    if (response.statusCode != 200) {
      throw Exception('Search failed (${response.statusCode})');
    }

    final payload = jsonDecode(response.body) as List<dynamic>;
    return payload
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final lat = double.tryParse('${item['lat']}');
          final lon = double.tryParse('${item['lon']}');
          if (lat == null || lon == null) {
            return null;
          }
          final address = (item['address'] as Map?)?.cast<String, dynamic>() ?? const {};
          final streetName = _streetFromAddress(address);
          final area = _areaFromAddress(address);
          final pincode = _postalCodeFromAddress(address);
          final city = (address['city'] ?? address['town'] ?? address['state'])?.toString();

          return MapPlaceSuggestion(
            displayName: (item['display_name'] as String?) ?? 'Unknown place',
            point: LatLng(lat, lon),
            streetName: streetName,
            area: area,
            pincode: pincode,
            city: city,
          );
        })
        .whereType<MapPlaceSuggestion>()
        .toList();
  }

  Future<ReverseLookupResult?> reverseLookup(LatLng point) async {
    final uri = Uri.https(_host, '/reverse', {
      'format': 'jsonv2',
      'lat': point.latitude.toString(),
      'lon': point.longitude.toString(),
      'zoom': '18',
      'addressdetails': '1',
    });

    final response = await http.get(uri, headers: _headers());
    if (response.statusCode != 200) {
      throw Exception('Reverse lookup failed (${response.statusCode})');
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final address = (payload['address'] as Map?)?.cast<String, dynamic>() ?? const {};
    final street = _streetFromAddress(address);
    final area = _areaFromAddress(address);
    final pincode = _postalCodeFromAddress(address);
    final title = street ??
        (payload['name'] as String?) ??
        (payload['display_name'] as String?)?.split(',').first ??
        'Selected location';

    return ReverseLookupResult(
      title: title,
      point: point,
      streetName: street,
      area: area,
      pincode: pincode,
      address: payload['display_name'] as String?,
    );
  }

  Map<String, String> _headers() {
    return const {
      'User-Agent': 'street_vendors_connect/1.0 (map-tab)',
      'Accept': 'application/json',
    };
  }

  String? _streetFromAddress(Map<String, dynamic> address) {
    final value = address['road'] ??
        address['pedestrian'] ??
        address['residential'] ??
        address['street'] ??
        address['neighbourhood'];
    return value?.toString();
  }

  String? _areaFromAddress(Map<String, dynamic> address) {
    final value = address['suburb'] ??
        address['city_district'] ??
        address['neighbourhood'] ??
        address['quarter'] ??
        address['hamlet'] ??
        address['village'] ??
        address['town'] ??
        address['city'];
    return value?.toString();
  }

  String? _postalCodeFromAddress(Map<String, dynamic> address) {
    final value = address['postcode'] ?? address['postal_code'];
    return value?.toString();
  }
}
