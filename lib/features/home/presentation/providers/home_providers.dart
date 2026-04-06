import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/vendor_service.dart';
import '../../../../shared/models/vendor_model.dart';
import '../../../../shared/providers/vendor_follow_provider.dart';

final vendorServiceProvider = Provider<VendorService>((ref) {
  return VendorService();
});

final selectedCategoryProvider = StateProvider<String>((ref) {
  return 'All Vendors';
});

final isGridViewProvider = StateProvider<bool>((ref) {
  return false;
});

final vendorsStreamProvider = StreamProvider<List<VendorModel>>((ref) {
  return ref.watch(vendorServiceProvider).streamVendors();
});

final filteredVendorsProvider = Provider<List<VendorModel>>((ref) {
  final selectedCategory = ref.watch(selectedCategoryProvider);
  final query = ref.watch(searchQueryProvider).toLowerCase();
  final vendorsAsync = ref.watch(vendorsStreamProvider);

  return vendorsAsync.maybeWhen(
    data: (vendors) {
      var filtered = vendors;

      if (selectedCategory != 'All Vendors') {
        filtered = filtered
            .where((vendor) =>
                vendor.category.toLowerCase() == selectedCategory.toLowerCase())
            .toList();
      }

      if (query.isNotEmpty) {
        filtered = filtered
            .where((vendor) =>
                vendor.name.toLowerCase().contains(query) ||
                vendor.description.toLowerCase().contains(query) ||
                vendor.category.toLowerCase().contains(query))
            .toList();
      }

      filtered.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      return filtered;
    },
    orElse: () => <VendorModel>[],
  );
});

final followedVendorsProvider = Provider<List<VendorModel>>((ref) {
  final followedIds = ref.watch(followedVendorIdsProvider);
  final vendors = ref.watch(filteredVendorsProvider);

  return vendors.where((vendor) => followedIds.contains(vendor.id)).toList();
});
