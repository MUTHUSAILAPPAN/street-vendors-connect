import 'package:flutter/material.dart';

import '../../core/utils/app_routes.dart';

class HomeActionButton extends StatelessWidget {
  const HomeActionButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Go to Home',
      onPressed: () => Navigator.pushNamed(context, AppRoutes.roleHome),
      icon: const Icon(Icons.home_rounded),
    );
  }
}
