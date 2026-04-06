import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_routes.dart';
import '../../../shared/widgets/custom_button.dart';
import 'providers/phone_auth_provider.dart';

class OtpVerifyScreen extends ConsumerStatefulWidget {
  const OtpVerifyScreen({super.key});

  @override
  ConsumerState<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends ConsumerState<OtpVerifyScreen> {
  final List<TextEditingController> _controllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  int _secondsLeft = 30;

  @override
  void initState() {
    super.initState();
    _tickTimer();
  }

  void _tickTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted || _secondsLeft == 0) {
        return;
      }
      setState(() => _secondsLeft -= 1);
      _tickTimer();
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(phoneAuthControllerProvider);
    final phoneText = _maskPhone(authState.phoneNumber ?? '');

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF07090D), Color(0xFF0D1C14), Color(0xFF07090D)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF121722),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: const Color(0x1F22C55E)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Verify Identity',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        authState.isRegistrationFlow ? 'Step 2/3' : 'Login verification',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (authState.isRegistrationFlow)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(100),
                        child: const LinearProgressIndicator(
                          value: 0.67,
                          minHeight: 9,
                          backgroundColor: Color(0xFF1D2230),
                          color: AppTheme.neonGreen,
                        ),
                      ),
                    const SizedBox(height: 10),
                    Text(
                      authState.isAdminSession
                          ? 'Enter the secure access code'
                          : 'Enter the 6-digit code sent to $phoneText',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(6, (index) {
                        return SizedBox(
                          width: 46,
                          child: TextField(
                            controller: _controllers[index],
                            focusNode: _focusNodes[index],
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 1,
                            onChanged: (value) {
                              if (value.isNotEmpty && index < 5) {
                                _focusNodes[index + 1].requestFocus();
                              }
                              if (value.isEmpty && index > 0) {
                                _focusNodes[index - 1].requestFocus();
                              }
                            },
                            decoration: const InputDecoration(
                              counterText: '',
                              contentPadding: EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    if (authState.errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          authState.errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    const SizedBox(height: 6),
                    CustomButton(
                      label: authState.isLoading ? 'Verifying...' : 'Verify & Login',
                      onPressed: authState.isLoading
                          ? null
                          : () async {
                              final otp = _controllers.map((e) => e.text).join();
                              if (otp.length != 6) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Enter complete 6-digit OTP')),
                                );
                                return;
                              }

                              final success = await ref
                                  .read(phoneAuthControllerProvider.notifier)
                                  .verifyOtp(otp);

                              if (!context.mounted) {
                                return;
                              }

                              if (!success) {
                                final latestError =
                                    ref.read(phoneAuthControllerProvider).errorMessage;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      latestError ?? 'Invalid OTP. Please try again.',
                                    ),
                                  ),
                                );
                                return;
                              }

                              final latestState = ref.read(phoneAuthControllerProvider);
                              if (latestState.isAdminSession) {
                                Navigator.pushNamedAndRemoveUntil(
                                  context,
                                  AppRoutes.adminDashboard,
                                  (route) => false,
                                );
                                return;
                              }

                              Navigator.pushNamedAndRemoveUntil(
                                context,
                                AppRoutes.roleHome,
                                (route) => false,
                              );
                            },
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _secondsLeft == 0 && !authState.isLoading
                          ? () async {
                              final success =
                                  await ref.read(phoneAuthControllerProvider.notifier).resendOtp();

                              if (!context.mounted) {
                                return;
                              }

                              if (success) {
                                setState(() => _secondsLeft = 30);
                                _tickTimer();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('OTP resent successfully')),
                                );
                              } else {
                                final latestError =
                                    ref.read(phoneAuthControllerProvider).errorMessage;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      latestError ?? 'Unable to resend OTP right now',
                                    ),
                                  ),
                                );
                              }
                            }
                          : null,
                      child: Text(
                        _secondsLeft == 0
                            ? 'Resend code'
                            : 'Resend in 00:${_secondsLeft.toString().padLeft(2, '0')}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                          return;
                        }
                        Navigator.pushNamed(
                          context,
                          authState.isRegistrationFlow ? AppRoutes.register : AppRoutes.login,
                        );
                      },
                      child: Text(
                        authState.isRegistrationFlow ? 'Back to registration' : 'Back to login',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _maskPhone(String value) {
    if (value.length <= 4) {
      return value;
    }

    final visible = value.substring(value.length - 4);
    return '${value.substring(0, 3)}******$visible';
  }
}
