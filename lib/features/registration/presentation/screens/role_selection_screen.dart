import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../providers/registration_flow_provider.dart';

class RoleSelectionScreen extends ConsumerWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedRole = ref.watch(registrationFlowProvider).selectedRole;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF06080C), Color(0xFF102317), Color(0xFF06080C)],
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
                const AppLogoHeader(size: 44),
                const SizedBox(height: 14),
                Text(
                  'Welcome to Street Vendors Connect',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Join as a Vendor or Resident',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 20),
                _roleCard(
                  context,
                  role: UserRole.vendor,
                  selectedRole: selectedRole,
                  icon: Icons.storefront_rounded,
                  title: 'Street Vendor',
                  description: 'Sell and notify customers in your area',
                  onTap: () => ref.read(registrationFlowProvider.notifier).setRole(UserRole.vendor),
                ),
                const SizedBox(height: 12),
                _roleCard(
                  context,
                  role: UserRole.resident,
                  selectedRole: selectedRole,
                  icon: Icons.home_rounded,
                  title: 'Resident',
                  description: 'Track vendors visiting your street',
                  onTap: () => ref.read(registrationFlowProvider.notifier).setRole(UserRole.resident),
                ),
                const Spacer(),
                CustomButton(
                  label: 'Continue',
                  onPressed: selectedRole == null
                      ? null
                      : () {
                          Navigator.pushNamed(context, AppRoutes.register);
                        },
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.login),
                  child: const Text('Already have an account? Login with OTP'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleCard(
    BuildContext context, {
    required UserRole role,
    required UserRole? selectedRole,
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    final selected = selectedRole == role;

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: const Color(0xFF161C26),
          border: Border.all(
            color: selected ? AppTheme.neonGreen : Colors.white12,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? const Color(0x3522C55E) : const Color(0xFF232A35),
              ),
              child: Icon(icon, color: selected ? AppTheme.neonGreen : Colors.white70),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(description, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: AppTheme.neonGreen),
          ],
        ),
      ),
    );
  }
}
