import 'package:flutter/material.dart';

import '../../core/utils/app_routes.dart';

class AppLogoLeading extends StatelessWidget {
  const AppLogoLeading({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => Navigator.pushNamedAndRemoveUntil(
            context,
            AppRoutes.roleHome,
            (route) => false,
          ),
          child: Image.asset(
            'assets/app_icon.png',
            width: size,
            height: size,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}

class AppLogoHeader extends StatelessWidget {
  const AppLogoHeader({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Image.asset(
        'assets/app_icon.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );
  }
}
