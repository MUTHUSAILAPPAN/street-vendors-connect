import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/models/vendor_model.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/providers/vendor_follow_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/app_search_bar.dart';
import '../../../../shared/widgets/connect_bottom_nav.dart';
import '../../../../shared/widgets/vendor_card.dart';
import '../providers/home_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _categories = [
    'All Vendors',
    'Vegetables',
    'Fruits',
    'Snacks',
    'Drinks',
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(vendorServiceProvider).seedDummyVendors();

      final profile = await ref.read(currentUserProfileProvider.future);
      final followedIds = (profile?.residentProfile?['followedVendorIds'] as List?)
              ?.cast<String>()
              .toSet() ??
          <String>{'green-valley-organic'};

      if (!mounted) {
        return;
      }

      ref.read(followedVendorIdsProvider.notifier).state = followedIds;
    });
  }

  @override
  Widget build(BuildContext context) {
    final selectedCategory = ref.watch(selectedCategoryProvider);
    final isGridView = ref.watch(isGridViewProvider);
    final vendorsAsync = ref.watch(vendorsStreamProvider);
    final vendors = ref.watch(filteredVendorsProvider);
    final followedIds = ref.watch(followedVendorIdsProvider);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          children: [
            Row(
              children: [
                const AppLogoLeading(size: 30),
                const SizedBox(width: 14),
                Text(
                  'Connect',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: AppTheme.neonGreen,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const Spacer(),
                _iconAction(
                  icon: Icons.favorite_outline_rounded,
                  onTap: () => Navigator.pushNamed(context, AppRoutes.followedVendors),
                ),
                const SizedBox(width: 8),
                _iconAction(
                  icon: Icons.notifications_none_rounded,
                  onTap: () => Navigator.pushNamed(context, AppRoutes.notifications),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppSearchBar(
              hintText: 'Search local vendors, snacks, or fruits...',
              onChanged: (value) {
                ref.read(searchQueryProvider.notifier).state = value;
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((category) {
                        final isSelected = category == selectedCategory;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(category),
                            selected: isSelected,
                            onSelected: (_) {
                              ref.read(selectedCategoryProvider.notifier).state = category;
                            },
                            labelStyle: TextStyle(
                              color: isSelected ? const Color(0xFF03220F) : Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                            selectedColor: AppTheme.neonGreen,
                            backgroundColor: const Color(0xFF1B202A),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B202A),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: IconButton(
                    onPressed: () {
                      ref.read(isGridViewProvider.notifier).state = !isGridView;
                    },
                    icon: Icon(isGridView ? Icons.grid_view_rounded : Icons.view_list_rounded),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            vendorsAsync.when(
              data: (_) {
                if (vendors.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: Text('No vendors found for this query/category.')),
                  );
                }

                if (isGridView) {
                  return GridView.builder(
                    itemCount: vendors.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.76,
                    ),
                    itemBuilder: (context, index) {
                      return _vendorMiniCard(vendors[index]);
                    },
                  );
                }

                return Column(
                  children: [
                    VendorCard(
                      vendor: vendors.first,
                      onTap: () => _openVendor(context, vendors.first),
                    ),
                    const SizedBox(height: 14),
                    _featuredCard(),
                    const SizedBox(height: 14),
                    ...vendors.skip(1).map(
                          (vendor) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _vendorListTile(vendor, followedIds.contains(vendor.id)),
                          ),
                        ),
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stackTrace) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text('Failed to load vendors: $error'),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const ConnectBottomNav(currentRoute: AppRoutes.home),
    );
  }

  Widget _iconAction({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFF1C222D),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon),
      ),
    );
  }

  Widget _featuredCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF033934), Color(0xFF071B21)],
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: AppTheme.neonGreen),
              SizedBox(width: 8),
              Text(
                'Morning Deals',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
              ),
            ],
          ),
          SizedBox(height: 6),
          Text('Get 20% off on all snack vendors before 10 AM.'),
        ],
      ),
    );
  }

  Widget _vendorListTile(VendorModel vendor, bool isFollowed) {
    return InkWell(
      onTap: () => _openVendor(context, vendor),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1F29),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundImage: NetworkImage(vendor.imageUrl),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vendor.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    vendor.isLive ? 'Live nearby' : 'Offline right now',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (isFollowed)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.favorite, color: AppTheme.neonGreen, size: 18),
              ),
            Text(
              '${vendor.distanceKm.toStringAsFixed(1)} km',
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _vendorMiniCard(VendorModel vendor) {
    return InkWell(
      onTap: () => _openVendor(context, vendor),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: const Color(0xFF171C25),
          image: DecorationImage(
            image: NetworkImage(vendor.imageUrl),
            fit: BoxFit.cover,
            colorFilter: const ColorFilter.mode(Color(0x66000000), BlendMode.darken),
          ),
        ),
        padding: const EdgeInsets.all(10),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vendor.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                '${vendor.distanceKm.toStringAsFixed(1)} km',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openVendor(BuildContext context, VendorModel vendor) {
    Navigator.pushNamed(context, AppRoutes.vendorProfile, arguments: vendor);
  }
}
