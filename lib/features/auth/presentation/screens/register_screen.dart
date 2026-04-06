import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_routes.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../registration/presentation/providers/registration_flow_provider.dart';
import '../providers/phone_auth_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  String _selectedCode = '+91';
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  static const _countryCodes = ['+91', '+1', '+44', '+971'];

  @override
  void initState() {
    super.initState();
    final draft = ref.read(registrationFlowProvider);
    _nameController.text = draft.fullName;
    _phoneController.text = draft.mobile;
    _emailController.text = draft.email;
    _passwordController.text = draft.password;
    _confirmPasswordController.text = draft.confirmPassword;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(phoneAuthControllerProvider);
    final registration = ref.watch(registrationFlowProvider);

    if (registration.selectedRole == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose your role before registration.')),
        );
        Navigator.pushReplacementNamed(context, AppRoutes.roleSelection);
      });
      return const Scaffold(body: SizedBox.shrink());
    }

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
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const AppLogoHeader(size: 42),
                const SizedBox(height: 14),
                Text(
                  'Registration',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: AppTheme.neonGreen,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Step 1/3 • Common details (${registration.selectedRole?.label ?? 'Select role'})',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(50),
                  child: const LinearProgressIndicator(
                    value: 0.34,
                    minHeight: 9,
                    backgroundColor: Color(0xFF1D2230),
                    color: AppTheme.neonGreen,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Full name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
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
                      child: TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Mobile Number'),
                        validator: (value) {
                          final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                          if (digits.length < 8) {
                            return 'Enter valid mobile number';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email (optional)'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password (optional)'),
                  validator: (value) {
                    if ((value ?? '').isNotEmpty && (value ?? '').length < 8) {
                      return 'Password should be at least 8 chars';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirm Password'),
                  validator: (value) {
                    if (_passwordController.text.isNotEmpty && value != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                CustomButton(
                  label: authState.isLoading ? 'Sending OTP...' : 'Continue with OTP',
                  onPressed: authState.isLoading
                      ? null
                      : () async {
                          if (!_formKey.currentState!.validate()) {
                            return;
                          }

                          final selectedRole = registration.selectedRole;
                          if (selectedRole == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Select a role before continuing')),
                            );
                            return;
                          }

                          final digits =
                              _phoneController.text.trim().replaceAll(RegExp(r'[^0-9]'), '');
                          final fullPhone = '$_selectedCode$digits';

                          ref.read(registrationFlowProvider.notifier).updateCommonFields(
                                fullName: _nameController.text.trim(),
                                mobile: fullPhone,
                                email: _emailController.text.trim(),
                                password: _passwordController.text,
                                confirmPassword: _confirmPasswordController.text,
                              );

                          final success = await ref
                              .read(phoneAuthControllerProvider.notifier)
                              .sendOtp(
                                fullPhone,
                                selectedRole: selectedRole,
                                isRegistrationFlow: true,
                              );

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
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                      return;
                    }
                    Navigator.pushNamed(context, AppRoutes.roleSelection);
                  },
                  child: const Text('Back to role selection'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
