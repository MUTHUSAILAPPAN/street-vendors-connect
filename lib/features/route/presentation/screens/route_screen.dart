import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/connect_bottom_nav.dart';

class RouteScreen extends ConsumerStatefulWidget {
  const RouteScreen({super.key});

  @override
  ConsumerState<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends ConsumerState<RouteScreen> {
  String? _selectedRouteSetId;
  bool _startingNavigation = false;
  bool _updatingProgress = false;
  bool _checkingGeofence = false;

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Route Preview'),
        actions: [
          IconButton(
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.notifications),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: profileAsync.when(
        data: (profile) {
          if (profile?.role != UserRole.vendor) {
            return const Center(
              child: Text('Route preview is available for vendors only.'),
            );
          }

          final vendorProfile =
              profile?.vendorProfile ?? const <String, dynamic>{};
          final routeSets = _routeSets(vendorProfile);
          if (routeSets.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'No saved route plan yet. Build and save a route from the map tab first.',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: Colors.white70),
                ),
              ),
            );
          }

          final activeRouteSetId =
              (vendorProfile['activeRouteSetId'] as String?)?.trim();
          _selectedRouteSetId ??= activeRouteSetId ?? routeSets.first.id;

          final selected = routeSets.firstWhere(
            (routeSet) => routeSet.id == _selectedRouteSetId,
            orElse: () => routeSets.first,
          );
          final activeIndex = selected.activeStopIndex;
          final hasActiveStop =
              activeIndex >= 0 && activeIndex < selected.routeStops.length;
          final canDepart = hasActiveStop;
          final canArriveManual = selected.routeStops.isNotEmpty;

          if (selected.routeStops.length < 2) {
            return const Center(
              child: Text('Selected route does not have enough stops.'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected.id,
                items: routeSets
                    .map(
                      (routeSet) => DropdownMenuItem<String>(
                        value: routeSet.id,
                        child: Text(routeSet.name),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedRouteSetId = value);
                  }
                },
                decoration: const InputDecoration(labelText: 'Route set'),
              ),
              const SizedBox(height: 10),
              Text(
                hasActiveStop
                    ? 'Current street: ${selected.routeStops[activeIndex].name}'
                    : 'No active street. Start navigation to begin with Street 1.',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _startingNavigation
                    ? null
                    : () => _startNavigation(profile!, selected),
                icon: _startingNavigation
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.navigation_rounded),
                label: const Text('Start Navigation'),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _checkingGeofence || _updatingProgress
                        ? null
                        : () => _checkAndMarkArrivalByGeofence(
                            profile!,
                            selected,
                          ),
                    icon: _checkingGeofence
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.gps_fixed_rounded),
                    label: const Text('Detect Arrival'),
                  ),
                  OutlinedButton.icon(
                    onPressed: !canArriveManual || _updatingProgress
                        ? null
                        : () => _markArrived(profile!, selected, manual: true),
                    icon: _updatingProgress
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.place_rounded),
                    label: const Text('Arrived'),
                  ),
                  OutlinedButton.icon(
                    onPressed: !canDepart || _updatingProgress
                        ? null
                        : () => _markDeparted(profile!, selected),
                    icon: const Icon(Icons.rocket_launch_rounded),
                    label: const Text('Departed'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  height: 280,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: selected.routeStops.first.point,
                      initialZoom: 14,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.none,
                      ),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'street_vendors_connect',
                      ),
                      if (selected.routePath.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: selected.routePath,
                              color: const Color(0x7722C55E),
                              strokeWidth: 16,
                            ),
                            Polyline(
                              points: selected.routePath,
                              color: const Color(0xFF22C55E),
                              strokeWidth: 6,
                            ),
                          ],
                        ),
                      if (selected.activeStopIndex >= 0 &&
                          selected.activeStopIndex < selected.routeStops.length)
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: selected
                                  .routeStops[selected.activeStopIndex]
                                  .point,
                              radius: selected.geofenceMeters.toDouble(),
                              useRadiusInMeter: true,
                              color: const Color(0x2234D399),
                              borderColor: const Color(0xFF34D399),
                              borderStrokeWidth: 2,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: selected.routeStops.asMap().entries.map((
                          entry,
                        ) {
                          return Marker(
                            point: entry.value.point,
                            width: 28,
                            height: 28,
                            child: Container(
                              decoration: BoxDecoration(
                                color: entry.key == selected.activeStopIndex
                                    ? const Color(0xFF34D399)
                                    : entry.key < selected.activeStopIndex
                                    ? const Color(0xFF14532D)
                                    : AppTheme.neonGreen,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.black,
                                  width: 2,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${entry.key + 1}',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ...selected.routeStops.asMap().entries.map((entry) {
                final index = entry.key;
                final stop = entry.value;
                final stateText = index == activeIndex
                    ? 'Current'
                    : index < activeIndex
                    ? 'Completed'
                    : 'Upcoming';
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: index == activeIndex
                          ? const Color(0xFF34D399)
                          : index < activeIndex
                          ? const Color(0xFF14532D)
                          : AppTheme.neonGreen,
                      foregroundColor: Colors.black,
                      child: Text('${index + 1}'),
                    ),
                    title: Text(stop.name),
                    subtitle: Text(stateText),
                  ),
                );
              }),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('Error: $error')),
      ),
      bottomNavigationBar: const ConnectBottomNav(
        currentRoute: AppRoutes.routePlanner,
      ),
    );
  }

  Future<void> _startNavigation(UserModel profile, _RouteSet selected) async {
    if (selected.routeStops.isEmpty) {
      return;
    }

    setState(() => _startingNavigation = true);
    try {
      await ref
          .read(userProfileServiceProvider)
          .activateVendorRouteSet(uid: profile.id, routeSetId: selected.id);
      await ref
          .read(userProfileServiceProvider)
          .updateVendorRouteProgress(
            uid: profile.id,
            routeSetId: selected.id,
            activeStopIndex: 0,
            activeStreet: selected.routeStops.first.name,
            isActive: true,
          );
      await ref
          .read(userProfileServiceProvider)
          .broadcastVendorRouteEvent(
            vendorUid: profile.id,
            vendorName: profile.displayName ?? 'Street Vendor',
            streetName: selected.routeStops.first.name,
            eventType: 'arrived',
            routeSetName: selected.name,
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Navigation started on ${selected.name} from street 1.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _startingNavigation = false);
      }
    }
  }

  Future<void> _checkAndMarkArrivalByGeofence(
    UserModel profile,
    _RouteSet selected,
  ) async {
    if (selected.routeStops.isEmpty) {
      return;
    }

    final activeIndex = selected.activeStopIndex < 0
        ? 0
        : selected.activeStopIndex;
    if (activeIndex >= selected.routeStops.length) {
      return;
    }

    setState(() => _checkingGeofence = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnack('Turn on location services to detect geofence arrival.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showSnack('Location permission is required for geofence detection.');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final target = selected.routeStops[activeIndex].point;
      final distanceMeters = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        target.latitude,
        target.longitude,
      );

      if (distanceMeters <= selected.geofenceMeters) {
        await _markArrived(profile, selected, manual: false);
      } else {
        _showSnack(
          'You are ${distanceMeters.toStringAsFixed(0)}m away from ${selected.routeStops[activeIndex].name}.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _checkingGeofence = false);
      }
    }
  }

  Future<void> _markArrived(
    UserModel profile,
    _RouteSet selected, {
    required bool manual,
  }) async {
    if (selected.routeStops.isEmpty) {
      return;
    }

    final activeIndex = selected.activeStopIndex < 0
        ? 0
        : selected.activeStopIndex;
    if (activeIndex >= selected.routeStops.length) {
      return;
    }

    setState(() => _updatingProgress = true);
    try {
      final stopName = selected.routeStops[activeIndex].name;
      await ref
          .read(userProfileServiceProvider)
          .updateVendorRouteProgress(
            uid: profile.id,
            routeSetId: selected.id,
            activeStopIndex: activeIndex,
            activeStreet: stopName,
            isActive: true,
          );
      await ref
          .read(userProfileServiceProvider)
          .broadcastVendorRouteEvent(
            vendorUid: profile.id,
            vendorName: profile.displayName ?? 'Street Vendor',
            streetName: stopName,
            eventType: 'arrived',
            routeSetName: selected.name,
          );
      _showSnack(
        manual
            ? 'Marked arrival at $stopName.'
            : 'Geofence confirmed arrival at $stopName.',
      );
    } finally {
      if (mounted) {
        setState(() => _updatingProgress = false);
      }
    }
  }

  Future<void> _markDeparted(UserModel profile, _RouteSet selected) async {
    if (selected.activeStopIndex < 0 ||
        selected.activeStopIndex >= selected.routeStops.length) {
      return;
    }

    setState(() => _updatingProgress = true);
    try {
      final currentIndex = selected.activeStopIndex;
      final currentStopName = selected.routeStops[currentIndex].name;
      final nextIndex = currentIndex + 1;
      final hasNext = nextIndex < selected.routeStops.length;

      await ref
          .read(userProfileServiceProvider)
          .broadcastVendorRouteEvent(
            vendorUid: profile.id,
            vendorName: profile.displayName ?? 'Street Vendor',
            streetName: currentStopName,
            eventType: 'departed',
            routeSetName: selected.name,
          );

      await ref
          .read(userProfileServiceProvider)
          .updateVendorRouteProgress(
            uid: profile.id,
            routeSetId: selected.id,
            activeStopIndex: hasNext ? nextIndex : -1,
            activeStreet: hasNext ? selected.routeStops[nextIndex].name : '',
            isActive: hasNext,
          );

      _showSnack(
        hasNext
            ? 'Moved to next street: ${selected.routeStops[nextIndex].name}'
            : 'Route completed for ${selected.name}.',
      );
    } finally {
      if (mounted) {
        setState(() => _updatingProgress = false);
      }
    }
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

List<_RouteSet> _routeSets(Map<String, dynamic> vendorProfile) {
  final rawSets = (vendorProfile['routeSets'] as List?) ?? const [];
  return rawSets
      .whereType<Map>()
      .map((data) {
        final map = data.cast<String, dynamic>();
        final id = (map['id'] as String?)?.trim() ?? '';
        if (id.isEmpty) {
          return null;
        }
        return _RouteSet(
          id: id,
          name: ((map['name'] as String?)?.trim().isNotEmpty ?? false)
              ? (map['name'] as String).trim()
              : 'Route',
          routeStops: _readRouteStops(map),
          routePath: _readRoutePath(map),
          geofenceMeters: (map['geofenceMeters'] as num?)?.toInt() ?? 20,
          activeStopIndex: (map['activeStopIndex'] as num?)?.toInt() ?? -1,
        );
      })
      .whereType<_RouteSet>()
      .toList();
}

List<_RouteStop> _readRouteStops(Map<String, dynamic> source) {
  final rawStops = (source['routeStops'] as List?) ?? const [];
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
        return _RouteStop(name: name, point: LatLng(lat, lng));
      })
      .whereType<_RouteStop>()
      .toList();
}

List<LatLng> _readRoutePath(Map<String, dynamic> source) {
  final rawPath = (source['routePath'] as List?) ?? const [];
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

class _RouteSet {
  const _RouteSet({
    required this.id,
    required this.name,
    required this.routeStops,
    required this.routePath,
    required this.geofenceMeters,
    required this.activeStopIndex,
  });

  final String id;
  final String name;
  final List<_RouteStop> routeStops;
  final List<LatLng> routePath;
  final int geofenceMeters;
  final int activeStopIndex;
}

class _RouteStop {
  const _RouteStop({required this.name, required this.point});

  final String name;
  final LatLng point;
}
