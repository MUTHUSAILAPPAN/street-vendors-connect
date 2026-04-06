import 'package:cloud_firestore/cloud_firestore.dart';

import '../../shared/models/user_model.dart';

class UserProfileService {
  UserProfileService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) {
    return _firestore.collection('users').doc(uid);
  }

  Stream<UserModel?> streamUserProfile(String uid) {
    return _userDoc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (data == null) {
        return null;
      }
      return UserModel.fromMap(snapshot.id, data);
    });
  }

  Future<UserModel?> getUserProfile(String uid) async {
    final snapshot = await _userDoc(uid).get();
    final data = snapshot.data();
    if (data == null) {
      return null;
    }
    return UserModel.fromMap(snapshot.id, data);
  }

  Future<void> updateDisplayName({
    required String uid,
    required String displayName,
  }) async {
    await _userDoc(
      uid,
    ).set({'displayName': displayName.trim()}, SetOptions(merge: true));
  }

  Future<void> updateUserRole({
    required String uid,
    required UserRole role,
  }) async {
    await _userDoc(uid).set({
      'role': role.value,
      'profileCompleted': false,
    }, SetOptions(merge: true));
  }

  Future<void> updateVendorVisitingStreets({
    required String uid,
    required List<String> visitingStreets,
  }) async {
    await _userDoc(uid).set({
      'vendorProfile': {
        'visitingStreets': visitingStreets,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Future<void> updateVendorPublicProfile({
    required String uid,
    String? displayName,
    String? bio,
    String? profilePhotoUrl,
    String? status,
    String? vehicleType,
    List<String>? menuItems,
    List<String>? currentActivities,
  }) async {
    final payload = <String, dynamic>{};
    final vendorProfile = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (displayName != null) {
      payload['displayName'] = displayName.trim();
      vendorProfile['fullName'] = displayName.trim();
    }
    if (bio != null) {
      vendorProfile['bio'] = bio.trim();
    }
    if (profilePhotoUrl != null) {
      vendorProfile['profilePhotoUrl'] = profilePhotoUrl.trim();
    }
    if (status != null) {
      vendorProfile['status'] = status.trim();
    }
    if (vehicleType != null) {
      vendorProfile['vehicleType'] = vehicleType.trim();
    }
    if (menuItems != null) {
      vendorProfile['menuItems'] = menuItems;
    }
    if (currentActivities != null) {
      vendorProfile['currentActivities'] = currentActivities;
    }

    payload['vendorProfile'] = vendorProfile;

    await _userDoc(uid).set(payload, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> getVendorFollowers(
    String vendorUid,
  ) async {
    final snapshot = await _firestore.collection('users').get();
    final followers = <Map<String, dynamic>>[];

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final profile = (data['residentProfile'] as Map?)
          ?.cast<String, dynamic>();
      final followedIds =
          (profile?['followedVendorIds'] as List?)?.cast<String>() ?? const [];
      if (!followedIds.contains(vendorUid)) {
        continue;
      }

      followers.add({
        'uid': doc.id,
        'name':
            data['displayName'] as String? ??
            data['phone'] as String? ??
            'Resident',
        'phone': data['phone'] as String? ?? '',
      });
    }

    return followers;
  }

  Stream<int> watchVendorFollowerCount(String vendorUid) {
    return _firestore.collection('users').snapshots().map((snapshot) {
      var count = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final profile = (data['residentProfile'] as Map?)
            ?.cast<String, dynamic>();
        final followedIds =
            (profile?['followedVendorIds'] as List?)?.cast<String>() ??
            const [];
        if (followedIds.contains(vendorUid)) {
          count++;
        }
      }
      return count;
    });
  }

  Future<void> updateResidentFollowedVendorIds({
    required String uid,
    required List<String> followedVendorIds,
  }) async {
    await _userDoc(uid).set({
      'residentProfile': {
        'followedVendorIds': followedVendorIds,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Future<void> saveVendorProfileSetup({
    required String uid,
    required String fullName,
    required String phone,
    required String businessName,
    required String description,
    required List<String> vendorTypes,
    required String operatingArea,
    String? operatingPincode,
    required List<String> visitingStreets,
    required String routeType,
    required String startTime,
    required String endTime,
    required List<String> daysAvailable,
    required String vehicleType,
    required bool notifyResidents,
    String? profilePhotoUrl,
    String? gender,
    String? idProofUrl,
  }) async {
    await _userDoc(uid).set({
      'displayName': fullName.trim(),
      'phone': phone.trim(),
      'role': UserRole.vendor.value,
      'profileCompleted': true,
      'vendorProfile': {
        'fullName': fullName.trim(),
        'businessName': businessName.trim(),
        'description': description.trim(),
        'vendorTypes': vendorTypes,
        'operatingArea': operatingArea.trim(),
        'operatingPincode': operatingPincode?.trim(),
        'visitingStreets': visitingStreets,
        'routeType': routeType,
        'startTime': startTime,
        'endTime': endTime,
        'daysAvailable': daysAvailable,
        'vehicleType': vehicleType.trim().isEmpty
            ? 'Cycle Cart'
            : vehicleType.trim(),
        'notifyResidents': notifyResidents,
        'profilePhotoUrl': profilePhotoUrl,
        'gender': gender,
        'idProofUrl': idProofUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Future<void> updateVendorRoutePlan({
    required String uid,
    required List<Map<String, dynamic>> routeStops,
    required List<GeoPoint> routePath,
    required List<String> routeSummary,
    String? vehicleType,
  }) async {
    final resolvedVehicleType = (vehicleType ?? 'Cycle Cart').trim();
    await _userDoc(uid).set({
      'vendorProfile': {
        'vehicleType': resolvedVehicleType.isEmpty
            ? 'Cycle Cart'
            : resolvedVehicleType,
        'routeStops': routeStops,
        'routePath': routePath,
        'routeSummary': routeSummary,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Future<void> saveVendorRouteSet({
    required String uid,
    required String routeSetId,
    required String routeSetName,
    required List<Map<String, dynamic>> routeStops,
    required List<GeoPoint> routePath,
    required List<String> routeSummary,
    required String vehicleType,
    required int geofenceMeters,
    required int activeStopIndex,
    required bool activate,
  }) async {
    final snapshot = await _userDoc(uid).get();
    final data = snapshot.data() ?? const <String, dynamic>{};
    final vendorProfile =
        (data['vendorProfile'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    final existingRouteSets =
        (vendorProfile['routeSets'] as List?)?.cast<Map>() ?? const [];

    final updatedRouteSets = <Map<String, dynamic>>[];
    var replaced = false;

    for (final routeSet in existingRouteSets) {
      final map = routeSet.cast<String, dynamic>();
      if ((map['id'] as String?) == routeSetId) {
        updatedRouteSets.add(
          _buildRouteSetMap(
            id: routeSetId,
            name: routeSetName,
            routeStops: routeStops,
            routePath: routePath,
            routeSummary: routeSummary,
            vehicleType: vehicleType,
            geofenceMeters: geofenceMeters,
            activeStopIndex: activeStopIndex,
            isActive: activate,
          ),
        );
        replaced = true;
      } else {
        updatedRouteSets.add(map);
      }
    }

    if (!replaced) {
      updatedRouteSets.add(
        _buildRouteSetMap(
          id: routeSetId,
          name: routeSetName,
          routeStops: routeStops,
          routePath: routePath,
          routeSummary: routeSummary,
          vehicleType: vehicleType,
          geofenceMeters: geofenceMeters,
          activeStopIndex: activeStopIndex,
          isActive: activate,
        ),
      );
    }

    final activeRouteId = activate
        ? routeSetId
        : vendorProfile['activeRouteSetId'];
    final resolvedActiveSet = updatedRouteSets.firstWhere(
      (routeSet) => (routeSet['id'] as String?) == activeRouteId,
      orElse: () => updatedRouteSets.first,
    );

    await _userDoc(uid).set({
      'vendorProfile': {
        'routeStops': resolvedActiveSet['routeStops'],
        'routePath': resolvedActiveSet['routePath'],
        'routeSummary': resolvedActiveSet['routeSummary'],
        'vehicleType': resolvedActiveSet['vehicleType'],
        'geofenceMeters': resolvedActiveSet['geofenceMeters'],
        'routeSets': updatedRouteSets,
        'activeRouteSetId': activeRouteId,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Future<void> activateVendorRouteSet({
    required String uid,
    required String routeSetId,
  }) async {
    final snapshot = await _userDoc(uid).get();
    final vendorProfile =
        (snapshot.data()?['vendorProfile'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    final existingRouteSets =
        (vendorProfile['routeSets'] as List?)?.cast<Map>() ?? const [];

    final updatedRouteSets = existingRouteSets.map((routeSet) {
      final map = routeSet.cast<String, dynamic>();
      map['isActive'] = (map['id'] as String?) == routeSetId;
      return map;
    }).toList();

    final selectedSet = updatedRouteSets.firstWhere(
      (routeSet) => (routeSet['id'] as String?) == routeSetId,
      orElse: () => <String, dynamic>{},
    );

    await _userDoc(uid).set({
      'vendorProfile': {
        if (selectedSet.isNotEmpty) 'routeStops': selectedSet['routeStops'],
        if (selectedSet.isNotEmpty) 'routePath': selectedSet['routePath'],
        if (selectedSet.isNotEmpty) 'routeSummary': selectedSet['routeSummary'],
        if (selectedSet.isNotEmpty) 'vehicleType': selectedSet['vehicleType'],
        if (selectedSet.isNotEmpty)
          'geofenceMeters': selectedSet['geofenceMeters'],
        'routeSets': updatedRouteSets,
        'activeRouteSetId': routeSetId,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Future<void> updateVendorRouteProgress({
    required String uid,
    required String routeSetId,
    required int activeStopIndex,
    required String activeStreet,
    required bool isActive,
  }) async {
    final snapshot = await _userDoc(uid).get();
    final vendorProfile =
        (snapshot.data()?['vendorProfile'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    final existingRouteSets =
        (vendorProfile['routeSets'] as List?)?.cast<Map>() ?? const [];

    final updatedRouteSets = existingRouteSets.map((routeSet) {
      final map = routeSet.cast<String, dynamic>();
      if ((map['id'] as String?) == routeSetId) {
        map['activeStopIndex'] = activeStopIndex;
        map['activeStreet'] = activeStreet;
        map['isActive'] = isActive;
      }
      return map;
    }).toList();

    await _userDoc(uid).set({
      'vendorProfile': {
        'routeSets': updatedRouteSets,
        'activeRouteSetId': routeSetId,
        'activeStopIndex': activeStopIndex,
        'activeStreet': activeStreet,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Future<void> broadcastVendorRouteEvent({
    required String vendorUid,
    required String vendorName,
    required String streetName,
    required String eventType,
    required String routeSetName,
  }) async {
    final usersSnapshot = await _firestore.collection('users').get();
    final writes = <Future<void>>[];

    for (final doc in usersSnapshot.docs) {
      final data = doc.data();
      final role = UserRoleX.fromValue(data['role'] as String?);
      var shouldNotify = false;

      if (role == UserRole.resident) {
        final residentProfile = (data['residentProfile'] as Map?)
            ?.cast<String, dynamic>();
        final followedIds =
            (residentProfile?['followedVendorIds'] as List?)?.cast<String>() ??
            const [];
        final residentStreet =
            (residentProfile?['streetName'] as String?)?.trim().toLowerCase() ??
            '';
        final residentArea =
            (residentProfile?['area'] as String?)?.trim().toLowerCase() ?? '';
        final targetStreet = streetName.trim().toLowerCase();

        shouldNotify =
            followedIds.contains(vendorUid) ||
            residentStreet.contains(targetStreet) ||
            residentArea.contains(targetStreet);
      }

      if (!shouldNotify) {
        continue;
      }

      writes.add(
        _firestore.collection('notifications').add({
          'userId': doc.id,
          'vendorUid': vendorUid,
          'vendorName': vendorName,
          'streetName': streetName,
          'routeSetName': routeSetName,
          'eventType': eventType,
          'title': eventType == 'arrived'
              ? '$vendorName arrived at $streetName'
              : '$vendorName moved on from $streetName',
          'body': eventType == 'arrived'
              ? '$vendorName is now at $streetName on route $routeSetName.'
              : '$vendorName has left $streetName and is heading to the next stop on $routeSetName.',
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        }),
      );
    }

    await Future.wait(writes);
  }

  Future<void> ensureVendorVehicleDefault({
    required String uid,
    Map<String, dynamic>? existingVendorProfile,
  }) async {
    final profile = existingVendorProfile;
    final existing = (profile?['vehicleType'] as String?)?.trim() ?? '';
    if (existing.isNotEmpty) {
      return;
    }

    await _userDoc(uid).set({
      'vendorProfile': {
        'vehicleType': 'Cycle Cart',
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Future<void> saveResidentProfileSetup({
    required String uid,
    required String fullName,
    required String phone,
    required String streetName,
    required String area,
    required String pincode,
    required List<String> preferredCategories,
    required bool notifyStreet,
    required bool notifyFavoriteVendor,
    required bool notifyNewVendor,
    String? landmark,
    String? profilePhotoUrl,
  }) async {
    await _userDoc(uid).set({
      'displayName': fullName.trim(),
      'phone': phone.trim(),
      'role': UserRole.resident.value,
      'profileCompleted': true,
      'residentProfile': {
        'fullName': fullName.trim(),
        'streetName': streetName.trim(),
        'area': area.trim(),
        'landmark': landmark?.trim(),
        'pincode': pincode.trim(),
        'preferredCategories': preferredCategories,
        'notifyStreet': notifyStreet,
        'notifyFavoriteVendor': notifyFavoriteVendor,
        'notifyNewVendor': notifyNewVendor,
        'profilePhotoUrl': profilePhotoUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  Map<String, dynamic> _buildRouteSetMap({
    required String id,
    required String name,
    required List<Map<String, dynamic>> routeStops,
    required List<GeoPoint> routePath,
    required List<String> routeSummary,
    required String vehicleType,
    required int geofenceMeters,
    required int activeStopIndex,
    required bool isActive,
  }) {
    return {
      'id': id,
      'name': name,
      'routeStops': routeStops,
      'routePath': routePath,
      'routeSummary': routeSummary,
      'vehicleType': vehicleType,
      'geofenceMeters': geofenceMeters,
      'activeStopIndex': activeStopIndex,
      'activeStreet': '',
      'isActive': isActive,
      'updatedAt': DateTime.now().toIso8601String(),
    };
  }
}
