import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/services/firebase_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/app_routes.dart';
import 'core/services/push_notification_service.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/auth/presentation/screens/register_screen.dart';
import 'features/auth/presentation/otp_verify_screen.dart';
import 'features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'features/followed/presentation/screens/followed_vendors_screen.dart';
import 'features/home/presentation/screens/home_screen.dart';
import 'features/home/presentation/screens/role_home_screen.dart';
import 'features/map/presentation/screens/map_view_screen.dart';
import 'features/notifications/presentation/screens/notifications_screen.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';
import 'features/onboarding/presentation/permissions_screen.dart';
import 'features/profile/presentation/screens/edit_profile_screen.dart';
import 'features/profile/presentation/screens/user_profile_screen.dart';
import 'features/registration/presentation/screens/resident_profile_setup_screen.dart';
import 'features/registration/presentation/screens/role_selection_screen.dart';
import 'features/registration/presentation/screens/vendor_profile_setup_screen.dart';
import 'features/route/presentation/screens/route_screen.dart';
import 'features/vendor/presentation/screens/vendor_dashboard_screen.dart';
import 'features/vendor/presentation/screens/vendor_profile_screen.dart';
import 'shared/providers/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await FirebaseService.initialize();
    runApp(const ProviderScope(child: NotificationBootstrapper(child: MyApp())));
  } catch (error) {
    runApp(AppStartupError(errorMessage: error.toString()));
  }
}

class NotificationBootstrapper extends ConsumerStatefulWidget {
  const NotificationBootstrapper({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationBootstrapper> createState() => _NotificationBootstrapperState();
}

class _NotificationBootstrapperState extends ConsumerState<NotificationBootstrapper> {
  final PushNotificationService _pushNotificationService = PushNotificationService();
  String? _registeredUid;

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);

    profileAsync.whenData((profile) {
      if (profile == null || profile.id == _registeredUid) {
        return;
      }

      _registeredUid = profile.id;
      _pushNotificationService.registerDeviceToken(uid: profile.id);
    });

    return widget.child;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(),
      initialRoute: AppRoutes.roleHome,
      routes: {
        AppRoutes.roleHome: (_) => const RoleHomeScreen(),
        AppRoutes.onboarding: (_) => const OnboardingScreen(),
        AppRoutes.permissions: (_) => const PermissionsScreen(),
        AppRoutes.roleSelection: (_) => const RoleSelectionScreen(),
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.register: (_) => const RegisterScreen(),
        AppRoutes.otpVerify: (_) => const OtpVerifyScreen(),
        AppRoutes.adminDashboard: (_) => const AdminDashboardScreen(),
        AppRoutes.home: (_) => const HomeScreen(),
        AppRoutes.vendorDashboard: (_) => const VendorDashboardScreen(),
        AppRoutes.mapView: (_) => const MapViewScreen(),
        AppRoutes.routePlanner: (_) => const RouteScreen(),
        AppRoutes.followedVendors: (_) => const FollowedVendorsScreen(),
        AppRoutes.userProfile: (_) => const UserProfileScreen(),
        AppRoutes.editProfile: (_) => const EditProfileScreen(),
        AppRoutes.notifications: (_) => const NotificationsScreen(),
        AppRoutes.vendorProfile: (_) => const VendorProfileScreen(),
        AppRoutes.vendorSetup: (_) => const VendorProfileSetupScreen(),
        AppRoutes.residentSetup: (_) => const ResidentProfileSetupScreen(),
      },
    );
  }
}

class AppStartupError extends StatelessWidget {
  const AppStartupError({super.key, required this.errorMessage});

  final String errorMessage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'App failed to start: $errorMessage',
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
