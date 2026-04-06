import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/app_routes.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/providers/vendor_follow_provider.dart';
import '../../../../shared/widgets/vendor_card.dart';
import '../../../home/presentation/providers/home_providers.dart';

class FollowedVendorsScreen extends ConsumerWidget {
  const FollowedVendorsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followedIds = ref.watch(followedVendorIdsProvider);
    final vendorsAsync = ref.watch(vendorsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Followed Vendors'),
      ),
      body: vendorsAsync.when(
        data: (vendors) {
          final followed = vendors.where((vendor) => followedIds.contains(vendor.id)).toList();

          if (followed.isEmpty) {
            return const Center(
              child: Text('No followed vendors yet. Follow vendors to see quick updates here.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: followed.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final vendor = followed[index];
              return VendorCard(
                vendor: vendor,
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.vendorProfile,
                  arguments: vendor,
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('Error loading followed vendors: $error')),
      ),
    );
  }
}
