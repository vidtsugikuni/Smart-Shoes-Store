import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_button.dart';
import '../../widgets/app_logo.dart';

class _OnboardingSlide {
  final IconData icon;
  final String badge;
  final String title;
  final String description;

  const _OnboardingSlide({
    required this.icon,
    required this.badge,
    required this.title,
    required this.description,
  });
}

/// Four-screen interactive onboarding showcasing the store experience.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  static const _slides = [
    _OnboardingSlide(
      icon: Icons.auto_awesome_rounded,
      badge: 'WELCOME',
      title: 'Welcome to\nSmart Shoe Store',
      description:
          'Step in Style with curated footwear built for performance, comfort, and bold everyday fashion.',
    ),
    _OnboardingSlide(
      icon: Icons.directions_run_rounded,
      badge: 'FRESH DROPS',
      title: 'Latest Sneakers\nCollection',
      description:
          'Explore limited sneakers, running runners, court basketball kicks, and casual staples from top brands.',
    ),
    _OnboardingSlide(
      icon: Icons.shopping_bag_rounded,
      badge: 'SEAMLESS',
      title: 'Easy Online\nOrdering',
      description:
          'Pick your exact size and colorway, add to cart in one tap, and check out effortlessly with Cash on Delivery.',
    ),
    _OnboardingSlide(
      icon: Icons.local_shipping_rounded,
      badge: 'EXPRESS',
      title: 'Fast Delivery\nService',
      description:
          'Track your order status in real time from Processing to Shipping right to your doorstep.',
    ),
  ];

  void _next() {
    if (_pageIndex < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _pageIndex == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const AppLogo(
                            size: 30,
                            borderRadius: 8,
                            showShadow: false,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Smart Shoe Store',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink(context),
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () => context.go('/login'),
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _pageIndex = i),
                    itemBuilder: (_, index) {
                      final slide = _slides[index];
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxHeight < 460;
                          final boxSize = compact ? 148.0 : 200.0;
                          return SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 8,
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: constraints.maxHeight - 16,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: boxSize,
                                    height: boxSize,
                                    decoration: BoxDecoration(
                                      gradient: AppColors.primaryGradient,
                                      borderRadius: BorderRadius.circular(36),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.primary
                                              .withValues(alpha: 0.25),
                                          blurRadius: 28,
                                          offset: const Offset(0, 12),
                                        ),
                                      ],
                                    ),
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Positioned(
                                          top: 18,
                                          right: 18,
                                          child: Container(
                                            width: 38,
                                            height: 38,
                                            decoration: BoxDecoration(
                                              color: Colors.white
                                                  .withValues(alpha: 0.16),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          slide.icon,
                                          size: compact ? 68 : 88,
                                          color: Colors.white,
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: compact ? 20 : 32),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.tint(context),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      slide.badge,
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11,
                                        letterSpacing: 1.3,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    slide.title,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          height: 1.18,
                                          color: AppColors.ink(context),
                                        ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    slide.description,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.muted(context),
                                      fontSize: 15,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_slides.length, (i) {
                          final active = i == _pageIndex;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: active ? 26 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.primary
                                  : AppColors.primary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 24),
                      GradientButton(
                        label: isLast ? 'Get Started' : 'Continue',
                        icon: isLast
                            ? Icons.arrow_forward_rounded
                            : Icons.chevron_right_rounded,
                        onPressed: _next,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
