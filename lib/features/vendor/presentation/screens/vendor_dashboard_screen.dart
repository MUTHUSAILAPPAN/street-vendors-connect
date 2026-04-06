import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/connect_bottom_nav.dart';

class VendorDashboardScreen extends ConsumerWidget {
  const VendorDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Vendor Dashboard'),
        actions: [
          IconButton(
            onPressed: () => Navigator.pushNamed(context, AppRoutes.notifications),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: profileAsync.when(
        data: (profile) {
          final status = (profile?.vendorProfile?['status'] as String?) ?? 'Available';
          final bio = (profile?.vendorProfile?['bio'] as String?) ??
              (profile?.vendorProfile?['description'] as String?) ??
              'Update your profile to show customers what you are serving today.';
          final name = (profile?.displayName?.trim().isNotEmpty ?? false)
              ? profile!.displayName!
              : 'Street Vendor';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF171B22), Color(0xFF10261A)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text('Current status: $status', style: const TextStyle(color: AppTheme.neonGreen)),
                    const SizedBox(height: 8),
                    Text(bio, style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _actionTile(
                context,
                icon: Icons.edit_rounded,
                title: 'Edit Profile',
                subtitle: 'Update bio, photo, menu, activities and serving streets',
                route: AppRoutes.editProfile,
              ),
              const SizedBox(height: 10),
              _actionTile(
                context,
                icon: Icons.visibility_rounded,
                title: 'Preview Public Profile',
                subtitle: 'See exactly what residents see',
                route: AppRoutes.vendorProfile,
              ),
              const SizedBox(height: 10),
              _actionTile(
                context,
                icon: Icons.route_rounded,
                title: 'Route Planner',
                subtitle: 'Plan today\'s serving route',
                route: AppRoutes.routePlanner,
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('Unable to load vendor dashboard: $error')),
      ),
      bottomNavigationBar: const ConnectBottomNav(currentRoute: AppRoutes.userProfile),
    );
  }

  Widget _actionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String route,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.pushNamed(context, route),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF171C25),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: Color(0x2522C55E),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppTheme.neonGreen),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
