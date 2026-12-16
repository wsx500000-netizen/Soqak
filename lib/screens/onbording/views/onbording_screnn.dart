import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../components/soqak_logo.dart';
import '../../../constants.dart';
import '../../../route/route_constants.dart';

class OnBordingScreen extends StatefulWidget {
  const OnBordingScreen({super.key});

  @override
  State<OnBordingScreen> createState() => _OnBordingScreenState();
}

class _OnBordingScreenState extends State<OnBordingScreen> {
  final _pageController = PageController();
  int _pageIndex = 0;

  static const _pages = [
    _OnboardingPageData(
      icon: Icons.directions_car_rounded,
      eyebrow: 'سيارات',
      title: 'سيارتك القادمة\nتبدأ من هنا',
      description:
          'تصفّح السيارات المعروضة في محافظات اليمن وتواصل مباشرة مع أصحابها.',
      colors: [Color(0xFF0D513F), Color(0xFF27836A)],
    ),
    _OnboardingPageData(
      icon: Icons.home_work_rounded,
      eyebrow: 'عقارات',
      title: 'اعثر على مكانك\nالمناسب',
      description: 'اكتشف العقارات المعروضة للبيع أو الإيجار بالقرب منك.',
      colors: [Color(0xFF0D513F), Color(0xFF27836A)],
    ),
    _OnboardingPageData(
      icon: Icons.devices_rounded,
      eyebrow: 'هواتف وشاشات',
      title: 'أجهزتك المفضلة\nعلى بُعد رسالة',
      description: 'قارن الخيارات وابحث عن هاتف أو شاشة تناسب احتياجك.',
      colors: [Color(0xFF493B20), Color(0xFF8F6826)],
    ),
    _OnboardingPageData(
      icon: Icons.weekend_rounded,
      eyebrow: 'أثاث ووظائف',
      title: 'أثث بيتك أو\nابدأ فرصتك الجديدة',
      description:
          'تسوّق الأثاث وابحث عن فرص العمل، أو انشر إعلانك ليصل للمهتمين.',
      colors: [Color(0xFF373148), Color(0xFF665A87)],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_pageIndex < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    await _finishOnboarding();
  }

  Future<void> _skip() => _finishOnboarding();

  Future<void> _finishOnboarding() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool('has_seen_onboarding', true);
      if (!saved) throw StateError('Unable to save onboarding preference.');
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        entryPointScreenRoute,
        (route) => false,
      );
    } catch (error) {
      debugPrint('Saving onboarding preference failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر حفظ اختيارك. حاول مجددًا.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLastPage = _pageIndex == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Column(
            children: [
              Row(
                children: [
                  const SoqakLogo(iconSize: 38, textSize: 20),
                  const Spacer(),
                  TextButton(onPressed: _skip, child: const Text('تخطي')),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (index) => setState(() => _pageIndex = index),
                  itemBuilder: (context, index) {
                    final page = _pages[index];
                    return AnimatedBuilder(
                      animation: _pageController,
                      builder: (context, child) {
                        final pagePosition = _pageController.hasClients
                            ? (_pageController.page ?? _pageIndex.toDouble())
                            : _pageIndex.toDouble();
                        final distance = (pagePosition - index).abs();
                        final scale = (1 - distance * 0.08).clamp(0.9, 1.0);
                        return Transform.scale(scale: scale, child: child);
                      },
                      child: _OnboardingPage(page: page),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _pages.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: index == _pageIndex ? 24 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: index == _pageIndex
                          ? accentColor
                          : theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _continue,
                  icon: Icon(
                    isLastPage
                        ? Icons.arrow_forward_rounded
                        : Icons.arrow_back_rounded,
                  ),
                  label: Text(isLastPage ? 'ابدأ الآن' : 'التالي'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _finishOnboarding,
                child: const Text('تصفح كزائر'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.colors,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
  final List<Color> colors;
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.page});

  final _OnboardingPageData page;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: double.infinity,
                height: constraints.maxHeight < 500 ? 210 : 270,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: page.colors,
                  ),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: 28,
                      right: 28,
                      child: _Orb(size: 66, opacity: 0.12),
                    ),
                    Positioned(
                      bottom: 26,
                      left: 32,
                      child: _Orb(size: 108, opacity: 0.08),
                    ),
                    Container(
                      width: 138,
                      height: 138,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                          width: 1.5,
                        ),
                      ),
                      child: Icon(page.icon, size: 68, color: accentColor),
                    ),
                    PositionedDirectional(
                      bottom: 26,
                      end: 22,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'سوقك الموثوق',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                page.eyebrow,
                style: textTheme.labelLarge?.copyWith(
                  color: accentColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                page.title,
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                page.description,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(height: 1.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: opacity),
          shape: BoxShape.circle,
        ),
      );
}
