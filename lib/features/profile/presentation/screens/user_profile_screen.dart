import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/connect_bottom_nav.dart';

class UserProfileScreen extends ConsumerWidget {
  const UserProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final authUserAsync = ref.watch(authStateChangesProvider);

    final routeName = ModalRoute.of(context)?.settings.name;

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Profile'),
        actions: [
          IconButton(
            onPressed: () => Navigator.pushNamed(context, AppRoutes.notifications),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: authUserAsync.when(
        data: (firebaseUser) {
          if (firebaseUser == null) {
            return _signedOutView(context);
          }

          return profileAsync.when(
            data: (profile) {
              if (profile == null) {
                return const Center(child: Text('Unable to load profile information.'));
              }

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF171C25),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 30,
                          backgroundColor: Color(0x3322C55E),
                          child: Icon(Icons.person, color: AppTheme.neonGreen, size: 30),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (profile.displayName?.trim().isNotEmpty ?? false)
                                    ? profile.displayName!
                                    : 'Connect User',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(profile.phone, style: const TextStyle(color: Colors.white70)),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0x2922C55E),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  profile.role == UserRole.vendor
                                      ? 'ROLE: STREET VENDOR'
                                      : 'ROLE: RESIDENT',
                                  style: const TextStyle(
                                    color: AppTheme.neonGreen,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _completenessSection(profile),
                  const SizedBox(height: 10),
                  _profileTile(
                    context,
                    icon: Icons.edit_rounded,
                    title: 'Edit Profile',
                    subtitle: 'Update details and setup information',
                    onTap: () => Navigator.pushNamed(context, AppRoutes.editProfile),
                  ),
                  _profileTile(
                    context,
                    icon: Icons.swap_horiz_rounded,
                    title: 'Request Role Change',
                    subtitle: 'Role change is restricted and needs admin approval',
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Role change request submitted for admin approval'),
                        ),
                      );
                    },
                  ),
                  if (profile.role == UserRole.resident)
                    _profileTile(
                      context,
                      icon: Icons.favorite_border_rounded,
                      title: 'Followed Vendors',
                      subtitle: 'Quick access to your vendor updates',
                      onTap: () => Navigator.pushNamed(context, AppRoutes.followedVendors),
                    ),
                  if (profile.role == UserRole.vendor)
                    _profileTile(
                      context,
                      icon: Icons.storefront_rounded,
                      title: 'Vendor Dashboard',
                      subtitle: 'Manage status, route and availability',
                      onTap: () => Navigator.pushNamed(context, AppRoutes.vendorDashboard),
                    ),
                  _profileTile(
                    context,
                    icon: Icons.logout_rounded,
                    title: 'Logout',
                    subtitle: 'Sign out and return to onboarding',
                    onTap: () async {
                      await ref.read(authServiceProvider).logout();
                      if (!context.mounted) {
                        return;
                      }
                      Navigator.pushNamedAndRemoveUntil(
                        context,
                        AppRoutes.onboarding,
                        (route) => false,
                      );
                    },
                  ),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => Center(child: Text('Profile error: $error')),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('Auth error: $error')),
      ),
      bottomNavigationBar: routeName == AppRoutes.userProfile
          ? const ConnectBottomNav(currentRoute: AppRoutes.userProfile)
          : null,
    );
  }

  Widget _completenessSection(UserModel profile) {
    var progress = 0.0;

    if ((profile.displayName?.trim().isNotEmpty ?? false)) {
      progress += 0.25;
    }
    if (profile.phone.trim().isNotEmpty) {
      progress += 0.25;
    }
    if (profile.profileCompleted) {
      progress += 0.25;
    }
    if ((profile.role == UserRole.vendor && profile.vendorProfile != null) ||
        (profile.role == UserRole.resident && profile.residentProfile != null)) {
      progress += 0.25;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF171C25),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Profile completeness ${(progress * 100).round()}%',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: const Color(0xFF1D2230),
              color: AppTheme.neonGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _signedOutView(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('You are signed out.'),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context,
              AppRoutes.onboarding,
              (route) => false,
            ),
            child: const Text('Go to onboarding'),
          ),
        ],
      ),
    );
  }

  Widget _profileTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF171C25),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0x2622C55E),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppTheme.neonGreen, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            ],
          ),
        ),
      ),
    );
  }
}
