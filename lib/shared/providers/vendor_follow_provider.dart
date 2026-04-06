import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/user_profile_service.dart';
import '../models/user_model.dart';

final residentFollowServiceProvider = Provider<UserProfileService>((ref) {
  return UserProfileService();
});

final followedVendorIdsProvider = StateProvider<Set<String>>((ref) {
  return <String>{'green-valley-organic'};
});

final searchQueryProvider = StateProvider<String>((ref) => '');

final selectedCountryCodeProvider = StateProvider<String>((ref) => '+91');
final selectedLoginRoleProvider = StateProvider<UserRole>((ref) => UserRole.resident);

final currentUserNameProvider = StateProvider<String>((ref) => 'Rahul Verma');
final currentUserPhoneProvider = StateProvider<String>((ref) => '+91 98765 43210');
