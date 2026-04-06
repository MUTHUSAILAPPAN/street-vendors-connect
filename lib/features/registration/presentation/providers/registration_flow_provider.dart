import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/user_model.dart';

class RegistrationFlowState {
  const RegistrationFlowState({
    required this.selectedRole,
    required this.fullName,
    required this.mobile,
    required this.email,
    required this.password,
    required this.confirmPassword,
    required this.vendorDraft,
    required this.residentDraft,
  });

  final UserRole? selectedRole;
  final String fullName;
  final String mobile;
  final String email;
  final String password;
  final String confirmPassword;
  final Map<String, dynamic> vendorDraft;
  final Map<String, dynamic> residentDraft;

  RegistrationFlowState copyWith({
    UserRole? selectedRole,
    String? fullName,
    String? mobile,
    String? email,
    String? password,
    String? confirmPassword,
    Map<String, dynamic>? vendorDraft,
    Map<String, dynamic>? residentDraft,
  }) {
    return RegistrationFlowState(
      selectedRole: selectedRole ?? this.selectedRole,
      fullName: fullName ?? this.fullName,
      mobile: mobile ?? this.mobile,
      email: email ?? this.email,
      password: password ?? this.password,
      confirmPassword: confirmPassword ?? this.confirmPassword,
      vendorDraft: vendorDraft ?? this.vendorDraft,
      residentDraft: residentDraft ?? this.residentDraft,
    );
  }

  static const initial = RegistrationFlowState(
    selectedRole: null,
    fullName: '',
    mobile: '',
    email: '',
    password: '',
    confirmPassword: '',
    vendorDraft: {},
    residentDraft: {},
  );

  bool get hasStrongPassword => password.length >= 8;
}

class RegistrationFlowController extends StateNotifier<RegistrationFlowState> {
  RegistrationFlowController() : super(RegistrationFlowState.initial);

  void setRole(UserRole role) {
    state = state.copyWith(selectedRole: role);
  }

  void updateCommonFields({
    String? fullName,
    String? mobile,
    String? email,
    String? password,
    String? confirmPassword,
  }) {
    state = state.copyWith(
      fullName: fullName,
      mobile: mobile,
      email: email,
      password: password,
      confirmPassword: confirmPassword,
    );
  }

  void updateVendorDraft(Map<String, dynamic> values) {
    final merged = {...state.vendorDraft, ...values};
    state = state.copyWith(vendorDraft: merged);
  }

  void updateResidentDraft(Map<String, dynamic> values) {
    final merged = {...state.residentDraft, ...values};
    state = state.copyWith(residentDraft: merged);
  }

  void clear() {
    state = RegistrationFlowState.initial;
  }
}

final registrationFlowProvider =
    StateNotifierProvider<RegistrationFlowController, RegistrationFlowState>((ref) {
  return RegistrationFlowController();
});
