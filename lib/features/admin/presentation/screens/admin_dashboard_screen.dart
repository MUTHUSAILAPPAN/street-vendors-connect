import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/widgets/app_logo.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Operations Console'),
        actions: [
          IconButton(
            onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context,
              AppRoutes.login,
              (route) => false,
            ),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            const Text(
              'Admin Metrics',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            const _StatsCards(),
            const SizedBox(height: 20),
            _actionTile(
              icon: Icons.map_outlined,
              title: 'Open live vendor map',
              subtitle: 'Inspect vendor routes and location visibility',
              onTap: () => Navigator.pushNamed(context, AppRoutes.mapView),
            ),
            const SizedBox(height: 10),
            _actionTile(
              icon: Icons.storefront_rounded,
              title: 'Open vendor dashboard',
              subtitle: 'Review active vendors and profile setup states',
              onTap: () => Navigator.pushNamed(context, AppRoutes.vendorDashboard),
            ),
            const SizedBox(height: 10),
            _actionTile(
              icon: Icons.home_rounded,
              title: 'Open resident home',
              subtitle: 'Preview the user app experience',
              onTap: () => Navigator.pushNamed(context, AppRoutes.home),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF151C27),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x3322C55E)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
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
                  const SizedBox(height: 2),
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

class _StatsCards extends StatelessWidget {
  const _StatsCards();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, usersSnapshot) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('vendors').snapshots(),
          builder: (context, vendorsSnapshot) {
            final isLoading =
                usersSnapshot.connectionState == ConnectionState.waiting ||
                    vendorsSnapshot.connectionState == ConnectionState.waiting;

            final users = usersSnapshot.data?.docs ?? const [];
            final vendors = vendorsSnapshot.data?.docs ?? const [];

            final residentCount = users.where((doc) => doc.data()['role'] == 'resident').length;
            final vendorUserCount = users.where((doc) => doc.data()['role'] == 'vendor').length;

            return Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    label: 'Residents',
                    value: isLoading ? '...' : '$residentCount',
                    color: const Color(0xFF60A5FA),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricCard(
                    label: 'Vendor Users',
                    value: isLoading ? '...' : '$vendorUserCount',
                    color: const Color(0xFFF59E0B),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricCard(
                    label: 'Vendor Profiles',
                    value: isLoading ? '...' : '${vendors.length}',
                    color: AppTheme.neonGreen,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF111723),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x2222C55E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
