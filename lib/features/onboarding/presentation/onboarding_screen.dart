import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_routes.dart';
import '../../../shared/widgets/custom_button.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPermissions() {
    Navigator.pushNamed(context, AppRoutes.permissions);
  }

  void _goNext() {
    if (_currentIndex == _slides.length - 1) {
      _goToPermissions();
      return;
    }

    _pageController.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentIndex];

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF07090D), Color(0xFF0D2118), Color(0xFF07090D)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Connect',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: AppTheme.neonGreen,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _goToPermissions,
                      child: const Text('Skip'),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (value) {
                      setState(() => _currentIndex = value);
                    },
                    itemBuilder: (context, index) {
                      final current = _slides[index];
                      return Column(
                        children: [
                          Container(
                            height: 340,
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0x281CC55E),
                              borderRadius: BorderRadius.circular(34),
                              border: Border.all(color: const Color(0x221CC55E)),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(30),
                              child: Image.network(
                                current.imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: const Color(0xFF141A23),
                                    alignment: Alignment.center,
                                    child: const Icon(Icons.storefront, size: 56),
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 34),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              current.title,
                              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    height: 1.16,
                                    color: Colors.white,
                                  ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              current.description,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: Colors.white70,
                                    height: 1.45,
                                  ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: List.generate(
                    _slides.length,
                    (index) => _indicator(index == _currentIndex),
                  ),
                ),
                const Spacer(),
                Text(
                  'CURRENT STEP',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        letterSpacing: 2,
                        color: Colors.white70,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  slide.stepLabel,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 18),
                CustomButton(
                  label: _currentIndex == _slides.length - 1 ? 'Continue' : 'Next',
                  icon: Icons.arrow_forward,
                  onPressed: _goNext,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _indicator(bool isActive) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.only(right: 8),
      width: isActive ? 40 : 14,
      height: 9,
      decoration: BoxDecoration(
        color: isActive ? AppTheme.neonGreen : Colors.white24,
        borderRadius: BorderRadius.circular(50),
      ),
    );
  }
}

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.stepLabel,
  });

  final String title;
  final String description;
  final String imageUrl;
  final String stepLabel;
}

const _slides = [
  _OnboardingSlide(
    title: 'Powering local\nvendors with\nvisibility',
    description:
        'Show your live location, update streets instantly, and reach nearby residents with confidence.',
    imageUrl:
        'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=1200&q=80',
    stepLabel: 'Discovery',
  ),
  _OnboardingSlide(
    title: 'Residents find\nwhat they need\nquickly',
    description:
        'Track trusted street vendors, follow favorites, and get practical daily updates right on time.',
    imageUrl:
        'https://images.unsplash.com/photo-1488459716781-31db52582fe9?auto=format&fit=crop&w=1200&q=80',
    stepLabel: 'Value',
  ),
  _OnboardingSlide(
    title: 'One system for\nroutes, alerts,\nand trust',
    description:
        'Vendors plan routes. Residents get street-level visibility. Everyone stays connected in one place.',
    imageUrl:
        'https://images.unsplash.com/photo-1486406146926-c627a92ad1ab?auto=format&fit=crop&w=1200&q=80',
    stepLabel: 'Clarity',
  ),
];
