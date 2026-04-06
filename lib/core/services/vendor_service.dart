import 'package:cloud_firestore/cloud_firestore.dart';

import '../../shared/models/vendor_model.dart';

class VendorService {
  VendorService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _vendorsCollection =>
      _firestore.collection('vendors');

  Stream<List<VendorModel>> streamVendors() {
    return _vendorsCollection.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => VendorModel.fromMap(doc.id, doc.data()))
          .toList();
    });
  }

  Future<void> syncVendorProfileToDiscovery({
    required String vendorUid,
    required String vendorId,
    required Map<String, dynamic> vendorProfile,
  }) async {
    final name = (vendorProfile['fullName'] as String?) ?? 'Street Vendor';
    final businessName = (vendorProfile['businessName'] as String?) ?? name;
    final description = (vendorProfile['description'] as String?) ?? '';
    final imageUrl = (vendorProfile['profilePhotoUrl'] as String?) ?? '';
    final vendorTypes = (vendorProfile['vendorTypes'] as List?)?.cast<String>() ?? const <String>[];
    final category = vendorTypes.isEmpty ? 'General' : vendorTypes.first;

    await _vendorsCollection.doc(vendorId).set(
      {
        'ownerId': vendorUid,
        'name': businessName.trim(),
        'category': category,
        'description': description.trim(),
        'imageUrl': imageUrl.trim(),
        'rating': 4.8,
        'followers': 0,
        'isLive': true,
        'distanceKm': 0.5,
        'latitude': 12.9349,
        'longitude': 77.6102,
        'isOpen': true,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> seedDummyVendors() async {
    final hasAnyData = await _vendorsCollection.limit(1).get();
    if (hasAnyData.docs.isNotEmpty) {
      return;
    }

    final dummyVendors = <VendorModel>[
      const VendorModel(
        id: 'green-valley-organic',
        ownerId: 'vendor-owner-1',
        name: 'Green Valley Organic',
        category: 'Vegetables',
        description: 'Freshly harvested seasonal vegetables and hand-picked fruits from nearby farms.',
        imageUrl: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=1200&q=80',
        rating: 4.9,
        followers: 1200,
        isLive: true,
        distanceKm: 0.4,
        latitude: 12.9349,
        longitude: 77.6102,
        isOpen: true,
      ),
      const VendorModel(
        id: 'avery-delights',
        ownerId: 'vendor-owner-2',
        name: "Avery's Delights",
        category: 'Snacks',
        description: 'Serving premium hand-rolled snacks and cold-pressed juices since 2018.',
        imageUrl: 'https://images.unsplash.com/photo-1526318472351-c75fcf070305?auto=format&fit=crop&w=1200&q=80',
        rating: 4.7,
        followers: 860,
        isLive: true,
        distanceKm: 1.1,
        latitude: 12.9313,
        longitude: 77.6221,
        isOpen: true,
      ),
      const VendorModel(
        id: 'mamas-street-pizza',
        ownerId: 'vendor-owner-3',
        name: "Mama's Street Pizza",
        category: 'Snacks',
        description: 'Wood-fired mini pizzas, quick bites, and evening combos under 10 minutes.',
        imageUrl: 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=1200&q=80',
        rating: 4.8,
        followers: 980,
        isLive: false,
        distanceKm: 1.8,
        latitude: 12.9292,
        longitude: 77.6050,
        isOpen: false,
      ),
      const VendorModel(
        id: 'urban-juice-hub',
        ownerId: 'vendor-owner-4',
        name: 'Urban Juice Hub',
        category: 'Drinks',
        description: 'Fresh sugarcane, lime mint coolers, and hydration combos all day long.',
        imageUrl: 'https://images.unsplash.com/photo-1497534446932-c925b458314e?auto=format&fit=crop&w=1200&q=80',
        rating: 4.6,
        followers: 640,
        isLive: true,
        distanceKm: 0.9,
        latitude: 12.9362,
        longitude: 77.6185,
        isOpen: true,
      ),
    ];

    final batch = _firestore.batch();
    for (final vendor in dummyVendors) {
      batch.set(_vendorsCollection.doc(vendor.id), vendor.toMap());
    }

    await batch.commit();
  }
}
