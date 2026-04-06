import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../providers/phone_auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  String _selectedCode = '+91';
  final _phoneController = TextEditingController();

  static const _countryCodes = ['+91', '+1', '+44', '+971'];

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(phoneAuthControllerProvider);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF06080C), Color(0xFF0B1D15), Color(0xFF06080C)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const AppLogoHeader(size: 42),
              const SizedBox(height: 14),
              Text(
                'OTP Login',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: AppTheme.neonGreen,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Login with your phone number',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Container(
                    width: 98,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151A23),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedCode,
                        items: _countryCodes
                            .map((code) => DropdownMenuItem(value: code, child: Text(code)))
                            .toList(),
                        onChanged: (value) {
                          if (value == null) {
                            return;
                          }
                          setState(() => _selectedCode = value);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Mobile Number'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (authState.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    authState.errorMessage!,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              CustomButton(
                label: authState.isLoading ? 'Sending OTP...' : 'Continue to OTP',
                onPressed: authState.isLoading
                    ? null
                    : () async {
                        final digits = _phoneController.text.trim().replaceAll(RegExp(r'[^0-9]'), '');
                        if (digits.length < 8) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Enter a valid phone number')),
                          );
                          return;
                        }

                        final fullPhone = '$_selectedCode$digits';
                        final success = await ref
                            .read(phoneAuthControllerProvider.notifier)
                            .sendOtp(fullPhone);

                        if (!context.mounted) {
                          return;
                        }

                        if (!success) {
                          final latestAuthState = ref.read(phoneAuthControllerProvider);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                latestAuthState.errorMessage ??
                                    'Unable to send OTP. Please try again.',
                              ),
                            ),
                          );
                          return;
                        }

                        Navigator.pushNamed(context, AppRoutes.otpVerify);
                      },
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, AppRoutes.roleSelection),
                child: const Text('New user? Register now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
