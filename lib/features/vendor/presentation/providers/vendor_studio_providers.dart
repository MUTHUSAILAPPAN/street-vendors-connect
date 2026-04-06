import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/providers/auth_provider.dart';

final vendorFollowerCountProvider = StreamProvider.family<int, String>((ref, vendorUid) {
  return ref.watch(userProfileServiceProvider).watchVendorFollowerCount(vendorUid);
});

final vendorFollowersProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, vendorUid) {
  return ref.watch(userProfileServiceProvider).getVendorFollowers(vendorUid);
});
