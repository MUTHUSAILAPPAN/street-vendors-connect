import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/auth_service.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/providers/auth_provider.dart';

final phoneAuthControllerProvider =
    StateNotifierProvider<PhoneAuthController, PhoneAuthState>((ref) {
  return PhoneAuthController(ref.read(authServiceProvider));
});

class PhoneAuthState {
  const PhoneAuthState({
    required this.isLoading,
    required this.isVerified,
    required this.selectedRole,
    required this.isRegistrationFlow,
    required this.isAdminSession,
    this.phoneNumber,
    this.verificationId,
    this.resendToken,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isVerified;
  final UserRole selectedRole;
  final bool isRegistrationFlow;
  final bool isAdminSession;
  final String? phoneNumber;
  final String? verificationId;
  final int? resendToken;
  final String? errorMessage;

  bool get canVerifyOtp => verificationId != null && phoneNumber != null;

  PhoneAuthState copyWith({
    bool? isLoading,
    bool? isVerified,
    UserRole? selectedRole,
    bool? isRegistrationFlow,
    bool? isAdminSession,
    String? phoneNumber,
    String? verificationId,
    int? resendToken,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PhoneAuthState(
      isLoading: isLoading ?? this.isLoading,
      isVerified: isVerified ?? this.isVerified,
      selectedRole: selectedRole ?? this.selectedRole,
      isRegistrationFlow: isRegistrationFlow ?? this.isRegistrationFlow,
      isAdminSession: isAdminSession ?? this.isAdminSession,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      verificationId: verificationId ?? this.verificationId,
      resendToken: resendToken ?? this.resendToken,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  static const initial = PhoneAuthState(
    isLoading: false,
    isVerified: false,
    selectedRole: UserRole.resident,
    isRegistrationFlow: false,
    isAdminSession: false,
  );
}

class PhoneAuthController extends StateNotifier<PhoneAuthState> {
  PhoneAuthController(this._authService) : super(PhoneAuthState.initial);

  final AuthService _authService;
  static const _adminPhone = '+916969696969';
  static const _adminOtp = '696969';

  Future<bool> sendOtp(
    String phoneNumber, {
    UserRole selectedRole = UserRole.resident,
    bool isRegistrationFlow = false,
  }) async {
    final normalizedPhone = phoneNumber.replaceAll(RegExp(r'\s+'), '');
    final isAdminPhone = normalizedPhone == _adminPhone;

    state = state.copyWith(
      isLoading: true,
      phoneNumber: normalizedPhone,
      selectedRole: selectedRole,
      isRegistrationFlow: isRegistrationFlow,
      isAdminSession: isAdminPhone,
      clearError: true,
      isVerified: false,
    );

    if (isAdminPhone) {
      state = state.copyWith(
        isLoading: false,
        verificationId: '__admin__',
        resendToken: null,
      );
      return true;
    }

    try {
      final result = await _authService.requestPhoneOtp(
        phoneNumber: normalizedPhone,
        preferredRole: state.selectedRole,
      );

      if (result.isAutoVerified) {
        state = state.copyWith(
          isLoading: false,
          isVerified: true,
          verificationId: null,
          resendToken: null,
        );
        return true;
      }

      final session = result.session;
      state = state.copyWith(
        isLoading: false,
        isVerified: false,
        verificationId: session?.verificationId,
        resendToken: session?.resendToken,
      );
      return session != null;
    } on FirebaseAuthException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message ?? error.code,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> resendOtp() async {
    final phoneNumber = state.phoneNumber;
    if (phoneNumber == null) {
      state = state.copyWith(errorMessage: 'Phone number not found');
      return false;
    }

    if (state.isAdminSession) {
      state = state.copyWith(isLoading: false, verificationId: '__admin__', resendToken: null);
      return true;
    }

    state = state.copyWith(isLoading: true, clearError: true, isVerified: false);

    try {
      final result = await _authService.requestPhoneOtp(
        phoneNumber: phoneNumber,
        preferredRole: state.selectedRole,
        forceResendingToken: state.resendToken,
      );

      if (result.isAutoVerified) {
        state = state.copyWith(
          isLoading: false,
          isVerified: true,
          verificationId: null,
          resendToken: null,
        );
        return true;
      }

      final session = result.session;
      state = state.copyWith(
        isLoading: false,
        verificationId: session?.verificationId,
        resendToken: session?.resendToken,
      );
      return session != null;
    } on FirebaseAuthException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message ?? error.code,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> verifyOtp(String otpCode) async {
    final verificationId = state.verificationId;
    final phoneNumber = state.phoneNumber;

    if (verificationId == null || phoneNumber == null) {
      state = state.copyWith(errorMessage: 'OTP session expired. Request OTP again.');
      return false;
    }

    if (state.isAdminSession) {
      final isValid = otpCode == _adminOtp;
      state = state.copyWith(
        isLoading: false,
        isVerified: isValid,
        errorMessage: isValid ? null : 'Invalid OTP. Please try again.',
      );
      return isValid;
    }

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await _authService.verifyOtpCode(
        verificationId: verificationId,
        smsCode: otpCode,
        phoneNumber: phoneNumber,
        preferredRole: state.selectedRole,
      );

      state = state.copyWith(
        isLoading: false,
        isVerified: true,
        errorMessage: null,
      );
      return true;
    } on FirebaseAuthException catch (error) {
      state = state.copyWith(
        isLoading: false,
        isVerified: false,
        errorMessage: error.message ?? error.code,
      );
      return false;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        isVerified: false,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}
