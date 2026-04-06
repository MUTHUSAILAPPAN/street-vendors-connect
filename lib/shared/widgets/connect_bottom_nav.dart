import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_routes.dart';

class ConnectBottomNav extends StatelessWidget {
  const ConnectBottomNav({
    super.key,
    required this.currentRoute,
  });

  final String currentRoute;

  @override
  Widget build(BuildContext context) {
    final items = <_NavItem>[
      const _NavItem(route: AppRoutes.home, icon: Icons.home_rounded, label: 'Home'),
      const _NavItem(route: AppRoutes.mapView, icon: Icons.map_rounded, label: 'Map'),
      const _NavItem(route: AppRoutes.routePlanner, icon: Icons.route_rounded, label: 'Route'),
      const _NavItem(route: AppRoutes.userProfile, icon: Icons.person_outline_rounded, label: 'Profile'),
    ];

    return Container(
      color: const Color(0xFF0E1219),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: items.map((item) {
          final isActive = item.route == currentRoute;

          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              if (isActive) {
                return;
              }
              Navigator.pushNamed(context, item.route);
            },
            child: Container(
              width: 76,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: isActive ? AppTheme.neonGreen : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.icon,
                    size: 18,
                    color: isActive ? const Color(0xFF03220F) : Colors.white70,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      color: isActive ? const Color(0xFF03220F) : Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.route,
    required this.icon,
    required this.label,
  });

  final String route;
  final IconData icon;
  final String label;
}
