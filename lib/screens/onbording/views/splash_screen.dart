import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../components/soqak_logo.dart';
import '../../../route/route_constants.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _openNextScreen();
  }

  Future<void> _openNextScreen() async {
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    if (!mounted) return;
    final hasSeenOnboarding = SharedPreferences.getInstance().then(
      (prefs) => prefs.getBool('has_seen_onboarding') ?? false,
    );
    final seen = await hasSeenOnboarding;
    if (!mounted) return;
    Navigator.pushReplacementNamed(
      context,
      seen ? entryPointScreenRoute : onbordingScreenRoute,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF121417),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final phase = _controller.value * math.pi * 2;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      _FloatingProduct(
                        icon: Icons.directions_car_rounded,
                        left: width * 0.13,
                        top: height * 0.2,
                        phase: phase,
                      ),
                      _FloatingProduct(
                        icon: Icons.phone_iphone_rounded,
                        right: width * 0.13,
                        top: height * 0.25,
                        phase: phase + 1,
                      ),
                      _FloatingProduct(
                        icon: Icons.tv_rounded,
                        left: width * 0.11,
                        bottom: height * 0.26,
                        phase: phase + 2,
                      ),
                      _FloatingProduct(
                        icon: Icons.headphones_rounded,
                        right: width * 0.12,
                        bottom: height * 0.3,
                        phase: phase + 3,
                      ),
                      _FloatingProduct(
                        icon: Icons.weekend_rounded,
                        right: width * 0.25,
                        top: height * 0.12,
                        phase: phase + 4,
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ScaleTransition(
                            scale:
                                Tween<double>(begin: 0.97, end: 1.03).animate(
                              CurvedAnimation(
                                parent: _controller,
                                curve: Curves.easeInOut,
                              ),
                            ),
                            child: const SoqakLogo(
                              iconSize: 84,
                              textSize: 38,
                              light: true,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Transform.rotate(
                            angle: -0.07,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text(
                                'بيع واشتري أي شيء في اليمن!',
                                style: TextStyle(
                                  color: Color(0xFF121417),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      );
}

class _FloatingProduct extends StatelessWidget {
  const _FloatingProduct({
    required this.icon,
    required this.phase,
    this.left,
    this.top,
    this.right,
    this.bottom,
  });

  final IconData icon;
  final double phase;
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;

  @override
  Widget build(BuildContext context) {
    final offset = math.sin(phase) * 9;
    return Positioned(
      left: left,
      top: top == null ? null : top! + offset,
      right: right,
      bottom: bottom == null ? null : bottom! + offset,
      child: Transform.rotate(
        angle: math.sin(phase) * 0.08,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Icon(icon, color: const Color(0xFFF59E0B), size: 25),
        ),
      ),
    );
  }
}
