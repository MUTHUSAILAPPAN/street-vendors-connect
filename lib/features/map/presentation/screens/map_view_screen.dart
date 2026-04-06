import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/services/map_search_service.dart';
import '../../../../core/services/route_path_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/models/vendor_model.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/connect_bottom_nav.dart';
import '../../../home/presentation/providers/home_providers.dart';

class MapViewScreen extends ConsumerStatefulWidget {
  const MapViewScreen({super.key});

  @override
  ConsumerState<MapViewScreen> createState() => _MapViewScreenState();
}

class _MapViewScreenState extends ConsumerState<MapViewScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final MapSearchService _mapSearchService = MapSearchService();
  final RoutePathService _routePathService = RoutePathService();

  Timer? _searchDebounce;
  bool _isFetchingLocation = false;
  bool _isSearching = false;
  bool _isSavingVendorStreets = false;
  bool _isBuildingRoute = false;
  bool _isSavingRoute = false;
  bool _isMapFocused = true;
  bool _loadedVendorStreets = false;
  bool _loadedRoutePlan = false;
  bool _isVendorViewMode = true;

  String? _searchError;
  LatLng? _currentLocation;
  String? _selectedStreetHint;
  String _vehicleType = _vehicleOptions.first;
  String? _activeRouteSetId;
  String _routeSetName = 'My Route 1';
  int _geofenceMeters = 20;
  int _activeStopIndex = -1;
  int _routeSetSerial = 1;

  List<MapPlaceSuggestion> _searchResults = [];
  final List<_RouteStop> _routeStops = <_RouteStop>[];
  final List<LatLng> _routePath = <LatLng>[];
  final List<String> _routeSummary = <String>[];
  final List<String> _vendorVisitingStreets = <String>[];
  final List<_RouteSet> _routeSets = <_RouteSet>[];

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _syncVendorStreets(UserModel? profile) {
    if (_loadedVendorStreets || profile?.role != UserRole.vendor) {
      return;
    }

    final vendorProfile = profile?.vendorProfile ?? const <String, dynamic>{};
    final storedStreets =
        (vendorProfile['visitingStreets'] as List?)?.cast<String>() ??
        const <String>[];
    _vendorVisitingStreets
      ..clear()
      ..addAll(storedStreets);

    final existingVehicle =
        (vendorProfile['vehicleType'] as String?)?.trim() ?? '';
    _vehicleType = existingVehicle.isEmpty
        ? _vehicleOptions.first
        : existingVehicle;

    _activeRouteSetId ??= (vendorProfile['activeRouteSetId'] as String?)
        ?.trim();
    final savedGeofence = (vendorProfile['geofenceMeters'] as num?)?.toInt();
    if (savedGeofence != null && savedGeofence >= 10 && savedGeofence <= 50) {
      _geofenceMeters = savedGeofence;
    }

    if (!_loadedRoutePlan) {
      _routeStops
        ..clear()
        ..addAll(_readRouteStops(vendorProfile));
      _routePath
        ..clear()
        ..addAll(_readRoutePath(vendorProfile));
      _routeSummary
        ..clear()
        ..addAll(_readRouteSummary(vendorProfile));
      _routeSets
        ..clear()
        ..addAll(_readRouteSets(vendorProfile));
      if (_routeSets.isNotEmpty) {
        final activeSet = _routeSets.firstWhere(
          (routeSet) => routeSet.id == _activeRouteSetId,
          orElse: () => _routeSets.first,
        );
        _activeRouteSetId = activeSet.id;
        _routeSetName = activeSet.name;
        _routeStops
          ..clear()
          ..addAll(activeSet.routeStops);
        _routePath
          ..clear()
          ..addAll(activeSet.routePath);
        _routeSummary
          ..clear()
          ..addAll(activeSet.routeSummary);
        _vehicleType = activeSet.vehicleType;
        _geofenceMeters = activeSet.geofenceMeters;
        _activeStopIndex = activeSet.activeStopIndex;
      }
      _routeSetSerial = _routeSets.length + 1;
      _loadedRoutePlan = true;
    }

    _loadedVendorStreets = true;
  }

  List<_RouteStop> _readRouteStops(Map<String, dynamic> vendorProfile) {
    final rawStops = (vendorProfile['routeStops'] as List?) ?? const [];
    return rawStops
        .whereType<Map>()
        .map((stopData) {
          final map = stopData.cast<String, dynamic>();
          final name = (map['name'] as String?)?.trim() ?? '';
          final lat = (map['latitude'] as num?)?.toDouble();
          final lng = (map['longitude'] as num?)?.toDouble();
          if (name.isEmpty || lat == null || lng == null) {
            return null;
          }
          return _RouteStop(
            id: (map['id'] as String?) ?? '${name}_${lat}_$lng',
            name: name,
            point: LatLng(lat, lng),
          );
        })
        .whereType<_RouteStop>()
        .toList();
  }

  List<LatLng> _readRoutePath(Map<String, dynamic> vendorProfile) {
    final rawPath = (vendorProfile['routePath'] as List?) ?? const [];
    final points = <LatLng>[];

    for (final item in rawPath) {
      if (item is GeoPoint) {
        points.add(LatLng(item.latitude, item.longitude));
        continue;
      }
      if (item is Map) {
        final map = item.cast<String, dynamic>();
        final lat = (map['latitude'] as num?)?.toDouble();
        final lng = (map['longitude'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          points.add(LatLng(lat, lng));
        }
      }
    }

    return points;
  }

  List<String> _readRouteSummary(Map<String, dynamic> vendorProfile) {
    return (vendorProfile['routeSummary'] as List?)?.cast<String>() ??
        const <String>[];
  }

  List<_RouteSet> _readRouteSets(Map<String, dynamic> vendorProfile) {
    final rawSets = (vendorProfile['routeSets'] as List?) ?? const [];
    return rawSets
        .whereType<Map>()
        .map((routeSetData) {
          final map = routeSetData.cast<String, dynamic>();
          final id = (map['id'] as String?)?.trim() ?? '';
          final name = (map['name'] as String?)?.trim() ?? 'Route';
          if (id.isEmpty) {
            return null;
          }
          return _RouteSet(
            id: id,
            name: name,
            routeStops: _readRouteStops(map),
            routePath: _readRoutePath(map),
            routeSummary:
                (map['routeSummary'] as List?)?.cast<String>() ??
                const <String>[],
            vehicleType:
                (map['vehicleType'] as String?)?.trim().isNotEmpty ?? false
                ? (map['vehicleType'] as String).trim()
                : _vehicleOptions.first,
            geofenceMeters: (map['geofenceMeters'] as num?)?.toInt() ?? 20,
            activeStopIndex: (map['activeStopIndex'] as num?)?.toInt() ?? -1,
            isActive: (map['isActive'] as bool?) ?? false,
          );
        })
        .whereType<_RouteSet>()
        .toList();
  }

  void _searchPlaces(String value) {
    final query = value.trim();
    _searchDebounce?.cancel();

    if (query.length < 2) {
      setState(() {
        _searchResults = const [];
        _searchError = null;
      });
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSearching = true;
        _searchError = null;
      });

      try {
        final results = await _mapSearchService.searchPlaces(query);
        if (!mounted) {
          return;
        }
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      } catch (_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _searchResults = const [];
          _isSearching = false;
          _searchError = 'Unable to search right now. Please try again.';
        });
      }
    });
  }

  Future<void> _goToCurrentLocation() async {
    setState(() => _isFetchingLocation = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showMessage('Turn on location services to use this feature.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('Location permission is required to fetch your location.');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final point = LatLng(position.latitude, position.longitude);

      if (!mounted) {
        return;
      }

      setState(() => _currentLocation = point);
      _mapController.move(point, 16);
      await _checkRouteGeofence(point);
    } catch (_) {
      _showMessage('Could not fetch your location right now.');
    } finally {
      if (mounted) {
        setState(() => _isFetchingLocation = false);
      }
    }
  }

  Future<void> _onSelectSearchResult(MapPlaceSuggestion place) async {
    _mapController.move(place.point, 16);
    final selectedName = place.streetName ?? place.displayName.split(',').first;
    _searchController.text = selectedName;
    setState(() {
      _searchResults = const [];
      _selectedStreetHint = selectedName;
      _isMapFocused = true;
    });

    await _showLocationActionDialog(
      locationName: selectedName,
      point: place.point,
      canAddToVendorStreets: place.isStreet,
    );
  }

  Future<void> _onMapTapped(LatLng point) async {
    setState(() => _isMapFocused = true);

    try {
      final lookup = await _mapSearchService.reverseLookup(point);
      if (!mounted || lookup == null) {
        return;
      }

      final locationName = lookup.streetName ?? lookup.title;
      setState(() => _selectedStreetHint = locationName);
      await _showLocationActionDialog(
        locationName: locationName,
        point: point,
        canAddToVendorStreets: lookup.isStreet,
      );
      await _checkRouteGeofence(point);
    } catch (_) {
      // Reverse lookup failures should not interrupt map interaction.
    }
  }

  Future<void> _showLocationActionDialog({
    required String locationName,
    required LatLng point,
    required bool canAddToVendorStreets,
  }) async {
    final profile = await ref.read(currentUserProfileProvider.future);
    final isVendor = profile?.role == UserRole.vendor;

    if (!mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF121722),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                locationName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Do you want to add this street?',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _addStopToRoute(locationName, point);
                  },
                  icon: const Icon(Icons.alt_route_rounded),
                  label: const Text('Add to route'),
                ),
              ),
              if (isVendor && canAddToVendorStreets) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _addToVendorVisitingStreets(locationName);
                    },
                    icon: const Icon(Icons.storefront_rounded),
                    label: const Text('Add to vendor visiting streets'),
                  ),
                ),
              ],
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addStopToRoute(String name, LatLng point) async {
    final duplicate = _routeStops.any(
      (stop) =>
          stop.name == name &&
          (stop.point.latitude - point.latitude).abs() < 0.0001 &&
          (stop.point.longitude - point.longitude).abs() < 0.0001,
    );
    if (duplicate) {
      _showMessage('$name is already in route.');
      return;
    }

    setState(() {
      _routeStops.add(
        _RouteStop(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: name,
          point: point,
        ),
      );
    });
    await _rebuildRoutePath();
    _showMessage('$name added to route.');
  }

  Future<void> _addToVendorVisitingStreets(String streetName) async {
    if (_vendorVisitingStreets.contains(streetName)) {
      _showMessage('$streetName already in visiting streets.');
      return;
    }

    setState(() => _vendorVisitingStreets.add(streetName));
    await _persistVendorVisitingStreets();
  }

  Future<void> _persistVendorVisitingStreets() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return;
    }

    setState(() => _isSavingVendorStreets = true);
    try {
      await ref
          .read(userProfileServiceProvider)
          .updateVendorVisitingStreets(
            uid: user.uid,
            visitingStreets: _vendorVisitingStreets,
          );
      _showMessage('Vendor visiting streets updated.');
    } catch (_) {
      _showMessage('Unable to update visiting streets right now.');
    } finally {
      if (mounted) {
        setState(() => _isSavingVendorStreets = false);
      }
    }
  }

  void _clearRoute() {
    setState(() {
      _routeStops.clear();
      _routePath.clear();
      _routeSummary.clear();
    });
  }

  Future<void> _rebuildRoutePath() async {
    if (_routeStops.length < 2) {
      setState(() {
        _routePath
          ..clear()
          ..addAll(_routeStops.map((stop) => stop.point));
        _routeSummary
          ..clear()
          ..addAll(_routeStops.map((stop) => stop.name));
      });
      return;
    }

    setState(() => _isBuildingRoute = true);
    try {
      final routeResult = await _routePathService.buildRoute(
        stops: _routeStops.map((stop) => stop.point).toList(),
        vehicleType: _vehicleType,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _routePath
          ..clear()
          ..addAll(
            routeResult.pathPoints.isEmpty
                ? _routeStops.map((stop) => stop.point)
                : routeResult.pathPoints,
          );
        _routeSummary
          ..clear()
          ..addAll(routeResult.routeSummary);
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _routePath
          ..clear()
          ..addAll(_routeStops.map((stop) => stop.point));
        _routeSummary
          ..clear()
          ..addAll(_routeStops.map((stop) => stop.name));
      });
      _showMessage('Could not load road route. Showing fallback path.');
    } finally {
      if (mounted) {
        setState(() => _isBuildingRoute = false);
      }
    }
  }

  Future<void> _checkRouteGeofence(LatLng point) async {
    if (_routeStops.isEmpty || _activeStopIndex >= _routeStops.length) {
      return;
    }

    final activeStop = _routeStops[_activeStopIndex];
    final distanceMeters = Geolocator.distanceBetween(
      point.latitude,
      point.longitude,
      activeStop.point.latitude,
      activeStop.point.longitude,
    );

    if (distanceMeters > _geofenceMeters) {
      return;
    }

    await _markStopArrived(_activeStopIndex, manual: false);
  }

  Future<void> _markStopArrived(int index, {required bool manual}) async {
    if (index < 0 || index >= _routeStops.length) {
      return;
    }

    setState(() {
      _activeStopIndex = index;
    });

    final user = FirebaseAuth.instance.currentUser;
    final profile = await ref.read(currentUserProfileProvider.future);
    if (user != null && profile != null && profile.role == UserRole.vendor) {
      final routeName = _routeSetName;
      final stopName = _routeStops[index].name;
      await ref
          .read(userProfileServiceProvider)
          .updateVendorRouteProgress(
            uid: user.uid,
            routeSetId: _activeRouteSetId ?? routeName,
            activeStopIndex: index,
            activeStreet: stopName,
            isActive: true,
          );
      await ref
          .read(userProfileServiceProvider)
          .broadcastVendorRouteEvent(
            vendorUid: user.uid,
            vendorName: profile.displayName ?? 'Street Vendor',
            streetName: stopName,
            eventType: 'arrived',
            routeSetName: routeName,
          );
    }

    _showMessage(
      manual
          ? 'Marked current street as arrived.'
          : 'Vendor reached $_selectedStreetHint',
    );
  }

  Future<void> _markStopDeparted(int index) async {
    if (index < 0 || index >= _routeStops.length) {
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    final profile = await ref.read(currentUserProfileProvider.future);
    final stopName = _routeStops[index].name;
    if (user != null && profile != null && profile.role == UserRole.vendor) {
      await ref
          .read(userProfileServiceProvider)
          .broadcastVendorRouteEvent(
            vendorUid: user.uid,
            vendorName: profile.displayName ?? 'Street Vendor',
            streetName: stopName,
            eventType: 'departed',
            routeSetName: _routeSetName,
          );
    }

    if (mounted &&
        index == _activeStopIndex &&
        index < _routeStops.length - 1) {
      setState(() => _activeStopIndex = index + 1);
    }

    if (user != null && profile != null && profile.role == UserRole.vendor) {
      await ref
          .read(userProfileServiceProvider)
          .updateVendorRouteProgress(
            uid: user.uid,
            routeSetId: _activeRouteSetId ?? _routeSetName,
            activeStopIndex: _activeStopIndex,
            activeStreet: index < _routeStops.length - 1
                ? _routeStops[_activeStopIndex].name
                : '',
            isActive: _activeStopIndex < _routeStops.length,
          );
    }

    _showMessage('Marked departure from $stopName.');
  }

  Future<void> _activateRouteSet(_RouteSet routeSet) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return;
    }

    await ref
        .read(userProfileServiceProvider)
        .activateVendorRouteSet(uid: user.uid, routeSetId: routeSet.id);

    setState(() {
      _activeRouteSetId = routeSet.id;
      _routeSetName = routeSet.name;
      _routeStops
        ..clear()
        ..addAll(routeSet.routeStops);
      _routePath
        ..clear()
        ..addAll(routeSet.routePath);
      _routeSummary
        ..clear()
        ..addAll(routeSet.routeSummary);
      _vehicleType = routeSet.vehicleType;
      _geofenceMeters = routeSet.geofenceMeters;
      _activeStopIndex = routeSet.activeStopIndex;
      _isVendorViewMode = false;
    });
  }

  void _createNewRouteSet() {
    setState(() {
      _activeRouteSetId = null;
      _routeSetName = 'My Route $_routeSetSerial';
      _routeStops.clear();
      _routePath.clear();
      _routeSummary.clear();
      _activeStopIndex = -1;
      _vehicleType = _vehicleOptions.first;
      _geofenceMeters = 20;
      _isVendorViewMode = false;
      _routeSetSerial++;
    });
  }

  Future<void> _saveRoutePlan() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _routeStops.length < 2) {
      return;
    }

    setState(() => _isSavingRoute = true);
    try {
      final summary = _routeSummary.isEmpty
          ? _routeStops.map((stop) => stop.name).toList()
          : _routeSummary;
      final routeSetId =
          _activeRouteSetId ?? DateTime.now().microsecondsSinceEpoch.toString();
      final resolvedRouteName = _routeSetName.trim().isEmpty
          ? 'My Route ${_routeSets.length + 1}'
          : _routeSetName.trim();
      final compressedRoutePath = _compressRoutePathForStorage(_routePath);
      await ref
          .read(userProfileServiceProvider)
          .saveVendorRouteSet(
            uid: user.uid,
            routeSetId: routeSetId,
            routeSetName: resolvedRouteName,
            geofenceMeters: _geofenceMeters,
            vehicleType: _vehicleType,
            activeStopIndex: _activeStopIndex,
            routeStops: _routeStops
                .asMap()
                .entries
                .map(
                  (entry) => {
                    'id': entry.value.id,
                    'name': entry.value.name,
                    'latitude': entry.value.point.latitude,
                    'longitude': entry.value.point.longitude,
                    'order': entry.key + 1,
                  },
                )
                .toList(),
            routePath: compressedRoutePath
                .map((point) => GeoPoint(point.latitude, point.longitude))
                .toList(),
            routeSummary: summary,
            activate: true,
          );

      setState(() {
        _activeRouteSetId = routeSetId;
        _routeSetName = resolvedRouteName;
        _routeSets.removeWhere((routeSet) => routeSet.id == routeSetId);
        _routeSets.add(
          _RouteSet(
            id: routeSetId,
            name: resolvedRouteName,
            routeStops: List<_RouteStop>.from(_routeStops),
            routePath: List<LatLng>.from(compressedRoutePath),
            routeSummary: List<String>.from(summary),
            vehicleType: _vehicleType,
            geofenceMeters: _geofenceMeters,
            activeStopIndex: _activeStopIndex,
            isActive: true,
          ),
        );
        _routeSetSerial = _routeSets.length + 1;
      });
      _showMessage('Route saved successfully.');
    } catch (_) {
      _showMessage('Unable to save route right now.');
    } finally {
      if (mounted) {
        setState(() => _isSavingRoute = false);
      }
    }
  }

  void _reorderRouteStops(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    if (oldIndex == newIndex) {
      return;
    }

    setState(() {
      final stop = _routeStops.removeAt(oldIndex);
      _routeStops.insert(newIndex, stop);
    });
    _rebuildRoutePath();
  }

  List<LatLng> _compressRoutePathForStorage(List<LatLng> points) {
    if (points.length <= 220) {
      return List<LatLng>.from(points);
    }

    final compressed = <LatLng>[points.first];
    final step = (points.length / 219).ceil();
    for (var index = step; index < points.length - 1; index += step) {
      compressed.add(points[index]);
    }
    compressed.add(points.last);
    return compressed;
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final selectedCategory = ref.watch(selectedCategoryProvider);
    final vendorsAsync = ref.watch(vendorsStreamProvider);
    final profileAsync = ref.watch(currentUserProfileProvider);

    profileAsync.whenData(_syncVendorStreets);

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Vendor Map'),
        actions: [
          IconButton(
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.notifications),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              onChanged: _searchPlaces,
              decoration: InputDecoration(
                hintText: 'Search street or place',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _isSearching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : (_searchController.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchResults = const [];
                                  _searchError = null;
                                });
                              },
                              icon: const Icon(Icons.close_rounded),
                            )),
              ),
            ),
            if (_searchError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _searchError!,
                    style: const TextStyle(
                      color: Colors.orangeAccent,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            if (_searchResults.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                constraints: const BoxConstraints(maxHeight: 180),
                decoration: BoxDecoration(
                  color: const Color(0xFF141A25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0x2222C55E)),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _searchResults.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1, color: Colors.white12),
                  itemBuilder: (context, index) {
                    final place = _searchResults[index];
                    return ListTile(
                      dense: true,
                      title: Text(
                        place.streetName ?? place.displayName.split(',').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        place.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                      onTap: () => _onSelectSearchResult(place),
                    );
                  },
                ),
              ),
            const SizedBox(height: 10),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final mapHeight =
                      constraints.maxHeight * (_isMapFocused ? 0.70 : 0.45);
                  return Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        height: mapHeight,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: vendorsAsync.when(
                                data: (vendors) {
                                  final filtered =
                                      selectedCategory == 'All Vendors'
                                      ? vendors
                                      : vendors
                                            .where(
                                              (v) =>
                                                  v.category ==
                                                  selectedCategory,
                                            )
                                            .toList();

                                  final vendorPoints = filtered
                                      .where(
                                        (vendor) =>
                                            vendor.latitude != 0 &&
                                            vendor.longitude != 0,
                                      )
                                      .map(
                                        (vendor) => _VendorPoint(
                                          vendor,
                                          LatLng(
                                            vendor.latitude,
                                            vendor.longitude,
                                          ),
                                        ),
                                      )
                                      .toList();

                                  final mapCenter = _routeStops.isNotEmpty
                                      ? _routeStops.first.point
                                      : (vendorPoints.isEmpty
                                            ? (_currentLocation ??
                                                  const LatLng(
                                                    12.9716,
                                                    77.5946,
                                                  ))
                                            : vendorPoints.first.point);

                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: FlutterMap(
                                      mapController: _mapController,
                                      options: MapOptions(
                                        initialCenter: mapCenter,
                                        initialZoom: 13,
                                        onTap: (_, point) {
                                          _onMapTapped(point);
                                        },
                                      ),
                                      children: [
                                        TileLayer(
                                          urlTemplate:
                                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                          userAgentPackageName:
                                              'street_vendors_connect',
                                        ),
                                        if (_routePath.length >= 2)
                                          PolylineLayer(
                                            polylines: [
                                              Polyline(
                                                points: _routePath,
                                                color: const Color(0x7722C55E),
                                                strokeWidth: 16,
                                              ),
                                              Polyline(
                                                points: _routePath,
                                                color: const Color(0xFF22C55E),
                                                strokeWidth: 6,
                                              ),
                                            ],
                                          ),
                                        if (_activeStopIndex >= 0 &&
                                            _activeStopIndex <
                                                _routeStops.length)
                                          CircleLayer(
                                            circles: [
                                              CircleMarker(
                                                point:
                                                    _routeStops[_activeStopIndex]
                                                        .point,
                                                radius: _geofenceMeters
                                                    .toDouble(),
                                                useRadiusInMeter: true,
                                                color: const Color(0x2234D399),
                                                borderColor: const Color(
                                                  0xFF34D399,
                                                ),
                                                borderStrokeWidth: 2,
                                              ),
                                            ],
                                          ),
                                        MarkerLayer(
                                          markers: [
                                            ...vendorPoints.map((entry) {
                                              return Marker(
                                                point: entry.point,
                                                width: 146,
                                                height: 48,
                                                child: _marker(
                                                  context,
                                                  vendor: entry.vendor,
                                                ),
                                              );
                                            }),
                                            ..._routeStops.asMap().entries.map((
                                              entry,
                                            ) {
                                              final index = entry.key;
                                              final stop = entry.value;
                                              return Marker(
                                                point: stop.point,
                                                width: 28,
                                                height: 28,
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    color:
                                                        index ==
                                                            _activeStopIndex
                                                        ? const Color(
                                                            0xFF34D399,
                                                          )
                                                        : index <
                                                              _activeStopIndex
                                                        ? const Color(
                                                            0xFF14532D,
                                                          )
                                                        : const Color(
                                                            0xFF22C55E,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                    border: Border.all(
                                                      color: const Color(
                                                        0xFF08100D,
                                                      ),
                                                      width: 2,
                                                    ),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: Text(
                                                    '${index + 1}',
                                                    style: const TextStyle(
                                                      color: Colors.black,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }),
                                            if (_currentLocation != null)
                                              Marker(
                                                point: _currentLocation!,
                                                width: 30,
                                                height: 30,
                                                child: const Icon(
                                                  Icons.my_location_rounded,
                                                  color: Color(0xFF60A5FA),
                                                  size: 22,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                loading: () => const Center(
                                  child: CircularProgressIndicator(),
                                ),
                                error: (error, stackTrace) =>
                                    Center(child: Text('Error: $error')),
                              ),
                            ),
                            Positioned(
                              right: 10,
                              top: 10,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  IconButton.filledTonal(
                                    onPressed: _isFetchingLocation
                                        ? null
                                        : _goToCurrentLocation,
                                    icon: _isFetchingLocation
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.my_location_rounded,
                                            size: 18,
                                          ),
                                    tooltip: 'My location',
                                  ),
                                  const SizedBox(height: 8),
                                  FilledButton.icon(
                                    onPressed: () =>
                                        setState(() => _isMapFocused = true),
                                    icon: const Icon(
                                      Icons.crop_free_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Focus map'),
                                  ),
                                ],
                              ),
                            ),
                            if (_isBuildingRoute)
                              const Positioned(
                                left: 10,
                                bottom: 10,
                                child: Chip(
                                  label: Text('Building road route...'),
                                  avatar: SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: NotificationListener<UserScrollNotification>(
                          onNotification: (notification) {
                            if (notification.direction !=
                                    ScrollDirection.idle &&
                                _isMapFocused) {
                              setState(() => _isMapFocused = false);
                            }
                            return false;
                          },
                          child: ListView(
                            padding: EdgeInsets.zero,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        ChoiceChip(
                                          label: const Text('View Vendors'),
                                          selected: _isVendorViewMode,
                                          onSelected: (value) {
                                            if (!value) return;
                                            setState(() {
                                              _isVendorViewMode = true;
                                            });
                                          },
                                          selectedColor: AppTheme.neonGreen,
                                          backgroundColor: const Color(
                                            0xFF171C25,
                                          ),
                                        ),
                                        ChoiceChip(
                                          label: const Text('Route Mode'),
                                          selected: !_isVendorViewMode,
                                          onSelected: (value) {
                                            if (!value) return;
                                            setState(() {
                                              _isVendorViewMode = false;
                                            });
                                          },
                                          selectedColor: AppTheme.neonGreen,
                                          backgroundColor: const Color(
                                            0xFF171C25,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (_isVendorViewMode) ...[
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 42,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: _categories.map((category) {
                                      final isSelected =
                                          category == selectedCategory;
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: ChoiceChip(
                                          label: Text(category),
                                          selected: isSelected,
                                          onSelected: (_) {
                                            ref
                                                    .read(
                                                      selectedCategoryProvider
                                                          .notifier,
                                                    )
                                                    .state =
                                                category;
                                          },
                                          selectedColor: AppTheme.neonGreen,
                                          backgroundColor: const Color(
                                            0xFF171C25,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ],
                              if (_selectedStreetHint != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    'Selected: $_selectedStreetHint',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              if (!_isVendorViewMode) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF121722),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0x2222C55E),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Expanded(
                                            child: Text(
                                              'Route Planner',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 170,
                                            child:
                                                DropdownButtonFormField<String>(
                                                  initialValue: _vehicleType,
                                                  items: _vehicleOptions
                                                      .map(
                                                        (vehicle) =>
                                                            DropdownMenuItem(
                                                              value: vehicle,
                                                              child: Text(
                                                                vehicle,
                                                              ),
                                                            ),
                                                      )
                                                      .toList(),
                                                  onChanged: (value) {
                                                    if (value == null) {
                                                      return;
                                                    }
                                                    setState(
                                                      () =>
                                                          _vehicleType = value,
                                                    );
                                                    _rebuildRoutePath();
                                                  },
                                                  decoration:
                                                      const InputDecoration(
                                                        labelText: 'Vehicle',
                                                      ),
                                                ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextFormField(
                                              initialValue: _routeSetName,
                                              decoration: const InputDecoration(
                                                labelText: 'Route set name',
                                              ),
                                              onChanged: (value) =>
                                                  _routeSetName = value,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: 110,
                                            child: DropdownButtonFormField<int>(
                                              initialValue: _geofenceMeters,
                                              items: const [10, 20, 30, 40, 50]
                                                  .map(
                                                    (meters) =>
                                                        DropdownMenuItem(
                                                          value: meters,
                                                          child: Text(
                                                            '$meters m',
                                                          ),
                                                        ),
                                                  )
                                                  .toList(),
                                              onChanged: (value) {
                                                if (value != null) {
                                                  setState(
                                                    () =>
                                                        _geofenceMeters = value,
                                                  );
                                                }
                                              },
                                              decoration: const InputDecoration(
                                                labelText: 'Fence',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: _createNewRouteSet,
                                              icon: const Icon(
                                                Icons.add_road_rounded,
                                              ),
                                              label: const Text(
                                                'New route set',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      if (_routeSets.isNotEmpty)
                                        DropdownButtonFormField<String>(
                                          initialValue: _activeRouteSetId,
                                          items: _routeSets
                                              .map<DropdownMenuItem<String>>(
                                                (routeSet) =>
                                                    DropdownMenuItem<String>(
                                                      value: routeSet.id,
                                                      child: Text(
                                                        routeSet.name,
                                                      ),
                                                    ),
                                              )
                                              .toList(),
                                          onChanged: (value) {
                                            if (value == null) {
                                              return;
                                            }
                                            final selected = _routeSets
                                                .firstWhere(
                                                  (routeSet) =>
                                                      routeSet.id == value,
                                                );
                                            _activateRouteSet(selected);
                                          },
                                          decoration: const InputDecoration(
                                            labelText: 'Saved route sets',
                                          ),
                                        ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Add stops from search/map, drag to reorder, then save route.',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      if (_routeStops.isEmpty)
                                        const Text(
                                          'No route stops yet. Tap map or search results and add stops.',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                          ),
                                        )
                                      else
                                        SizedBox(
                                          height: min(
                                            220,
                                            56.0 * _routeStops.length + 16,
                                          ),
                                          child: ReorderableListView.builder(
                                            itemCount: _routeStops.length,
                                            onReorder: _reorderRouteStops,
                                            buildDefaultDragHandles: false,
                                            itemBuilder: (context, index) {
                                              final stop = _routeStops[index];
                                              return Card(
                                                key: ValueKey(stop.id),
                                                margin: const EdgeInsets.only(
                                                  bottom: 6,
                                                ),
                                                child: ListTile(
                                                  leading: CircleAvatar(
                                                    backgroundColor:
                                                        index ==
                                                            _activeStopIndex
                                                        ? const Color(
                                                            0xFF34D399,
                                                          )
                                                        : const Color(
                                                            0xFF14532D,
                                                          ),
                                                    foregroundColor:
                                                        Colors.black,
                                                    child: Text('${index + 1}'),
                                                  ),
                                                  title: Text(stop.name),
                                                  subtitle: Text(
                                                    index == _activeStopIndex
                                                        ? 'Active street'
                                                        : index <
                                                              _activeStopIndex
                                                        ? 'Completed'
                                                        : 'Upcoming',
                                                  ),
                                                  trailing: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      if (index ==
                                                          _activeStopIndex)
                                                        IconButton(
                                                          icon: const Icon(
                                                            Icons
                                                                .rocket_launch_rounded,
                                                          ),
                                                          onPressed: () =>
                                                              _markStopDeparted(
                                                                index,
                                                              ),
                                                        ),
                                                      if (index ==
                                                          _activeStopIndex)
                                                        IconButton(
                                                          icon: const Icon(
                                                            Icons.place_rounded,
                                                          ),
                                                          onPressed: () =>
                                                              _markStopArrived(
                                                                index,
                                                                manual: true,
                                                              ),
                                                        ),
                                                      ReorderableDragStartListener(
                                                        index: index,
                                                        child: const Icon(
                                                          Icons
                                                              .drag_handle_rounded,
                                                        ),
                                                      ),
                                                      IconButton(
                                                        icon: const Icon(
                                                          Icons
                                                              .delete_outline_rounded,
                                                        ),
                                                        onPressed: () {
                                                          setState(() {
                                                            _routeStops
                                                                .removeAt(
                                                                  index,
                                                                );
                                                          });
                                                          _rebuildRoutePath();
                                                        },
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: _routeStops.isEmpty
                                                ? null
                                                : _clearRoute,
                                            icon: const Icon(
                                              Icons.clear_rounded,
                                            ),
                                            label: const Text('Clear route'),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: FilledButton.icon(
                                              onPressed:
                                                  _isSavingRoute ||
                                                      _routeStops.length < 2
                                                  ? null
                                                  : _saveRoutePlan,
                                              icon: _isSavingRoute
                                                  ? const SizedBox(
                                                      width: 14,
                                                      height: 14,
                                                      child:
                                                          CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color: Colors.white,
                                                          ),
                                                    )
                                                  : const Icon(
                                                      Icons.save_rounded,
                                                    ),
                                              label: const Text(
                                                'Save route plan',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: _routeSets
                                            .map<Widget>(
                                              (routeSet) => ActionChip(
                                                label: Text(routeSet.name),
                                                avatar: Icon(
                                                  routeSet.id ==
                                                          _activeRouteSetId
                                                      ? Icons
                                                            .check_circle_rounded
                                                      : Icons.route_rounded,
                                                ),
                                                onPressed: () =>
                                                    _activateRouteSet(routeSet),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                    ],
                                  ),
                                ),
                              ] else ...[
                                const SizedBox(height: 10),
                                const Text(
                                  'View Vendors mode shows all vendors. Tap a vendor to open profile and route preview.',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              profileAsync.when(
                                data: (profile) {
                                  final isVendor =
                                      profile?.role == UserRole.vendor;
                                  if (!isVendor) {
                                    return const SizedBox.shrink();
                                  }

                                  return Container(
                                    width: double.infinity,
                                    margin: const EdgeInsets.only(top: 10),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF121722),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0x2222C55E),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Vendor Visiting Streets',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        if (_vendorVisitingStreets.isEmpty)
                                          const Text(
                                            'No streets selected yet. Tap map/search and add streets.',
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 12,
                                            ),
                                          )
                                        else
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: _vendorVisitingStreets
                                                .map(
                                                  (street) => Chip(
                                                    label: Text(street),
                                                    onDeleted: () async {
                                                      setState(
                                                        () =>
                                                            _vendorVisitingStreets
                                                                .remove(street),
                                                      );
                                                      await _persistVendorVisitingStreets();
                                                    },
                                                  ),
                                                )
                                                .toList(),
                                          ),
                                        const SizedBox(height: 8),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton.icon(
                                            onPressed: _isSavingVendorStreets
                                                ? null
                                                : _persistVendorVisitingStreets,
                                            icon: _isSavingVendorStreets
                                                ? const SizedBox(
                                                    width: 14,
                                                    height: 14,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                  )
                                                : const Icon(
                                                    Icons.save_rounded,
                                                  ),
                                            label: const Text('Save streets'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                loading: () => const SizedBox.shrink(),
                                error: (error, stackTrace) =>
                                    const SizedBox.shrink(),
                              ),
                              const SizedBox(height: 80),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const ConnectBottomNav(
        currentRoute: AppRoutes.mapView,
      ),
    );
  }

  Widget _marker(BuildContext context, {required VendorModel vendor}) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.vendorProfile,
        arguments: vendor,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xEE161B25),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x5522C55E)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_on, color: AppTheme.neonGreen, size: 18),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                vendor.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _categories = ['All Vendors', 'Vegetables', 'Fruits', 'Snacks', 'Drinks'];
const _vehicleOptions = ['Cycle Cart', 'Bike', 'Auto Cart', 'Van', 'Truck'];

class _RouteSet {
  const _RouteSet({
    required this.id,
    required this.name,
    required this.routeStops,
    required this.routePath,
    required this.routeSummary,
    required this.vehicleType,
    required this.geofenceMeters,
    required this.activeStopIndex,
    required this.isActive,
  });

  final String id;
  final String name;
  final List<_RouteStop> routeStops;
  final List<LatLng> routePath;
  final List<String> routeSummary;
  final String vehicleType;
  final int geofenceMeters;
  final int activeStopIndex;
  final bool isActive;
}

class _RouteStop {
  const _RouteStop({required this.id, required this.name, required this.point});

  final String id;
  final String name;
  final LatLng point;
}

class _VendorPoint {
  const _VendorPoint(this.vendor, this.point);

  final VendorModel vendor;
  final LatLng point;
}
