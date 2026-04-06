import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/user_model.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../onboarding/presentation/onboarding_screen.dart';
import '../../../registration/presentation/screens/resident_profile_setup_screen.dart';
import '../../../registration/presentation/screens/vendor_profile_setup_screen.dart';
import '../../../vendor/presentation/screens/vendor_dashboard_screen.dart';
import 'home_screen.dart';

class RoleHomeScreen extends ConsumerWidget {
  const RoleHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateChangesProvider);

    return authAsync.when(
      data: (firebaseUser) {
        if (firebaseUser == null) {
          return const OnboardingScreen();
        }

        final profileAsync = ref.watch(currentUserProfileProvider);
        return profileAsync.when(
          data: (profile) {
            if (profile == null) {
              return const LoginScreen();
            }
            if (!profile.profileCompleted) {
              if (profile.role == UserRole.vendor) {
                return const VendorProfileSetupScreen();
              }
              return const ResidentProfileSetupScreen();
            }

            if (profile.role == UserRole.vendor) {
              return const VendorDashboardScreen();
            }
            return const HomeScreen();
          },
          loading: () => const _GateLoading(),
          error: (error, stackTrace) => _GateError(message: error.toString()),
        );
      },
      loading: () => const _GateLoading(),
      error: (error, stackTrace) => _GateError(message: error.toString()),
    );
  }
}

class _GateLoading extends StatelessWidget {
  const _GateLoading();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _GateError extends StatelessWidget {
  const _GateError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text('Unable to load user profile: $message'),
        ),
      ),
    );
  }
}
