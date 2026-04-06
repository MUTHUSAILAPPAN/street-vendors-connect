import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/models/vendor_model.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/providers/vendor_follow_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../providers/vendor_studio_providers.dart';

class VendorProfileScreen extends ConsumerWidget {
  const VendorProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routeArg = ModalRoute.of(context)?.settings.arguments;

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Vendor Profile'),
        actions: [
          IconButton(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Share link copied to clipboard')),
            ),
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: ref.watch(currentUserProfileProvider).when(
            data: (profile) {
              final routeVendor = routeArg is VendorModel ? routeArg : null;
              final selfVendor = _vendorFromProfile(profile);
              final model = routeVendor ?? selfVendor ?? _fallbackVendor;
              final isSelfPreview = routeVendor == null && profile?.role == UserRole.vendor;

              final followed = ref.watch(followedVendorIdsProvider).contains(model.id);
              final followerCountAsync = isSelfPreview
                  ? ref.watch(vendorFollowerCountProvider(profile!.id))
                  : null;

              final activities = isSelfPreview
                  ? ((profile?.vendorProfile?['currentActivities'] as List?)?.cast<String>() ??
                      const <String>[])
                  : const <String>[];
              final menuItems = isSelfPreview
                  ? ((profile?.vendorProfile?['menuItems'] as List?)?.cast<String>() ??
                      const <String>[])
                  : const <String>[];
              final streets = isSelfPreview
                  ? ((profile?.vendorProfile?['visitingStreets'] as List?)?.cast<String>() ??
                      const <String>[])
                  : const <String>[];
              final status = isSelfPreview
                  ? (profile?.vendorProfile?['status'] as String?) ?? (model.isLive ? 'Live' : 'Offline')
                  : (model.isLive ? 'Live' : 'Offline');

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      CircleAvatar(radius: 34, backgroundImage: NetworkImage(model.imageUrl)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              model.name,
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              model.category,
                              style: const TextStyle(
                                color: AppTheme.neonGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(model.description, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 10),
                  if (followerCountAsync != null)
                    followerCountAsync.when(
                      data: (count) => Text('Followers: $count', style: const TextStyle(color: Colors.white70)),
                      loading: () => const Text('Followers: ...', style: TextStyle(color: Colors.white70)),
                      error: (error, stackTrace) => const Text('Followers unavailable', style: TextStyle(color: Colors.white70)),
                    )
                  else
                    Text('Followers: ${model.followers}', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161B25),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _stat('Rating', model.rating.toStringAsFixed(1)),
                        _stat('Followers', followerCountAsync == null ? '${model.followers}' : 'Live'),
                        _stat('Status', status.toUpperCase()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!isSelfPreview)
                    ElevatedButton(
                      onPressed: () async {
                        final notifier = ref.read(followedVendorIdsProvider.notifier);
                        final current = {...notifier.state};
                        if (current.contains(model.id)) {
                          current.remove(model.id);
                        } else {
                          current.add(model.id);
                        }
                        notifier.state = current;

                        final authUser = ref.read(authStateChangesProvider).valueOrNull;
                        if (authUser != null) {
                          await ref.read(userProfileServiceProvider).updateResidentFollowedVendorIds(
                                uid: authUser.uid,
                                followedVendorIds: current.toList(),
                              );
                        }
                      },
                      child: Text(followed ? 'Unfollow Vendor' : 'Follow Vendor'),
                    ),
                  const SizedBox(height: 12),
                  _routePreviewSection(context, vendorProfile: profile?.vendorProfile),
                  if (isSelfPreview) ...[
                    _section('Current Activities', activities),
                    _section('Menu Highlights', menuItems),
                    _section('Serving Streets', streets),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => Navigator.pushNamed(context, AppRoutes.editProfile),
                      child: const Text('Edit Public Profile'),
                    ),
                  ],
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => Center(child: Text('Unable to load vendor profile: $error')),
          ),
    );
  }

  Widget _routePreviewSection(BuildContext context, {Map<String, dynamic>? vendorProfile}) {
    final profile = vendorProfile ?? const <String, dynamic>{};
    final routeSets = (profile['routeSets'] as List?)?.cast<Map>() ?? const [];
    final activeRouteSetId = (profile['activeRouteSetId'] as String?)?.trim();

    if (routeSets.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF171C25),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Text(
          'No route set by this vendor yet.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    final selected = routeSets
        .map((routeSet) => routeSet.cast<String, dynamic>())
        .firstWhere(
          (routeSet) => (routeSet['id'] as String?) == activeRouteSetId,
          orElse: () => routeSets.first.cast<String, dynamic>(),
        );

    final routeStops = _readRouteStops(selected);
    final routePath = _readRoutePath(selected, routeStops);
    final routeSummary = (selected['routeSummary'] as List?)?.cast<String>() ?? const <String>[];

    if (routeStops.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF171C25),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Text(
          'No route set by this vendor yet.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF171C25),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Active Route', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 220,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: routeStops.first.point,
                  initialZoom: 14,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'street_vendors_connect',
                  ),
                  if (routePath.length >= 2)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: routePath,
                          color: const Color(0x7722C55E),
                          strokeWidth: 14,
                        ),
                        Polyline(
                          points: routePath,
                          color: const Color(0xFF22C55E),
                          strokeWidth: 5,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: routeStops.asMap().entries.map((entry) {
                      final isActive = entry.key == ((selected['activeStopIndex'] as num?)?.toInt() ?? -1);
                      return Marker(
                        point: entry.value.point,
                        width: 28,
                        height: 28,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isActive ? const Color(0xFF34D399) : const Color(0xFF14532D),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${entry.key + 1}',
                            style: const TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Route: ${(selected['name'] as String?) ?? 'Active Route'}',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 8),
          ...routeStops.asMap().entries.map(
                (entry) => Text('${entry.key + 1}. ${entry.value.name}', style: const TextStyle(color: Colors.white70)),
              ),
          if (routeSummary.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Road Path', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            ...routeSummary.asMap().entries.map(
                  (entry) => Text('${entry.key + 1}. ${entry.value}', style: const TextStyle(color: Colors.white70)),
                ),
          ],
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.neonGreen,
            fontWeight: FontWeight.w700,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 4),
        Text(label.toUpperCase(), style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }

  Widget _section(String title, List<String> entries) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF171C25),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (entries.isEmpty)
              const Text('No updates yet.', style: TextStyle(color: Colors.white70))
            else
              ...entries.map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('- $entry', style: const TextStyle(color: Colors.white70)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  VendorModel? _vendorFromProfile(UserModel? profile) {
    if (profile == null || profile.role != UserRole.vendor) {
      return null;
    }

    final vendorProfile = profile.vendorProfile ?? const <String, dynamic>{};
    final name = (profile.displayName?.trim().isNotEmpty ?? false)
        ? profile.displayName!
        : (vendorProfile['businessName'] as String?) ?? 'Street Vendor';

    return VendorModel(
      id: profile.id,
      ownerId: profile.id,
      name: name,
      category: ((vendorProfile['vendorTypes'] as List?)?.cast<String>() ?? const <String>['General'])
          .join(', '),
      description: (vendorProfile['bio'] as String?) ??
          (vendorProfile['description'] as String?) ??
          'Serving your neighborhood with fresh products.',
      imageUrl: (vendorProfile['profilePhotoUrl'] as String?) ??
          'https://images.unsplash.com/photo-1526318472351-c75fcf070305?auto=format&fit=crop&w=1200&q=80',
      rating: 4.8,
      followers: 0,
      isLive: ((vendorProfile['status'] as String?) ?? '').toLowerCase() != 'offline',
      distanceKm: 0.0,
      latitude: 0.0,
      longitude: 0.0,
      isOpen: true,
    );
  }

  List<_RouteStop> _readRouteStops(Map<String, dynamic> routeSet) {
    final rawStops = (routeSet['routeStops'] as List?) ?? const [];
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

  List<LatLng> _readRoutePath(Map<String, dynamic> routeSet, List<_RouteStop> routeStops) {
    final rawPath = (routeSet['routePath'] as List?) ?? const [];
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
    return points.isEmpty ? routeStops.map((stop) => stop.point).toList() : points;
  }
}

class _RouteStop {
  const _RouteStop({required this.name, required this.point});

  final String name;
  final LatLng point;
}

const _fallbackVendor = VendorModel(
  id: 'fallback',
  ownerId: 'fallback',
  name: 'Vendor',
  category: 'General',
  description: 'Vendor profile is not available.',
  imageUrl: 'https://images.unsplash.com/photo-1526318472351-c75fcf070305?auto=format&fit=crop&w=1200&q=80',
  rating: 4.8,
  followers: 0,
  isLive: true,
  distanceKm: 0,
  latitude: 0,
  longitude: 0,
  isOpen: true,
);
