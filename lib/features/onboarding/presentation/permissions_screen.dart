import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_routes.dart';
import '../../../shared/widgets/custom_button.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  bool _locationGranted = false;
  bool _notificationsReady = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadPermissionState();
  }

  Future<void> _loadPermissionState() async {
    final location = await Geolocator.checkPermission();
    if (!mounted) {
      return;
    }
    setState(() {
      _locationGranted =
          location == LocationPermission.always || location == LocationPermission.whileInUse;
      // Notification permission is deferred until notification setup until a dedicated plugin is added.
      _notificationsReady = true;
    });
  }

  Future<void> _requestLocation() async {
    setState(() => _busy = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enable device location services first.')),
          );
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (!mounted) {
        return;
      }

      final granted =
          permission == LocationPermission.always || permission == LocationPermission.whileInUse;
      setState(() => _locationGranted = granted);

      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location denied. You can enable it later in settings.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF07090D), Color(0xFF0E2119), Color(0xFF07090D)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Allow essentials',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: AppTheme.neonGreen,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Set up permissions for live vendor tracking and timely alerts.',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 18),
                _permissionCard(
                  icon: Icons.my_location_rounded,
                  title: 'Location Access',
                  subtitle: 'Find nearby vendors, routes, and street-level updates.',
                  granted: _locationGranted,
                  actionLabel: _locationGranted ? 'Granted' : 'Allow',
                  onTap: _locationGranted || _busy ? null : _requestLocation,
                ),
                const SizedBox(height: 10),
                _permissionCard(
                  icon: Icons.notifications_active_rounded,
                  title: 'Notifications',
                  subtitle: 'Get arrival alerts and neighborhood vendor updates.',
                  granted: _notificationsReady,
                  actionLabel: 'Ready',
                  onTap: null,
                ),
                const SizedBox(height: 10),
                _permissionCard(
                  icon: Icons.shield_rounded,
                  title: 'Privacy Safe',
                  subtitle: 'You can change all permissions later from settings.',
                  granted: true,
                  actionLabel: 'Understood',
                  onTap: null,
                ),
                const Spacer(),
                CustomButton(
                  label: 'Continue',
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.roleSelection),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _permissionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool granted,
    required String actionLabel,
    required VoidCallback? onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF171C25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: granted ? const Color(0x6622C55E) : Colors.white12),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: granted ? const Color(0x2A22C55E) : const Color(0xFF252C38),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: granted ? AppTheme.neonGreen : Colors.white70),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 3),
                Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: onTap,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
