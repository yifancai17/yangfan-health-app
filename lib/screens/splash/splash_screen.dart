import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../providers/user_provider.dart';
import '../onboarding/onboarding_screen.dart';
import '../main_shell.dart';

const _quotes = [
  '这个世界因你而美好',
  '每一天都是新的开始',
  '你已经很勇敢了',
  '慢慢来，比较快',
  '康复不是终点，是一种生活方式',
  '你值得被温柔以待',
  '今天能撑过来，明天也可以',
  '微小的进步也是进步',
  '你不是一个人在走',
  '扬帆起航，风会来的',
];

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final String _quote;
  late final AnimationController _ctrl;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _quote = _quotes[Random().nextInt(_quotes.length)];

    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();

    Future.delayed(const Duration(seconds: 2), _navigate);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _navigate() async {
    if (!mounted) return;
    final userProvider = context.read<UserProvider>();

    // Poll until UserProvider.init() has finished (max 3s)
    int waited = 0;
    while (!userProvider.onboardingComplete && userProvider.profile == null && waited < 3000) {
      await Future.delayed(const Duration(milliseconds: 50));
      waited += 50;
      // If onboarding is not complete but we've waited long enough, proceed
      if (waited >= 500 && !userProvider.onboardingComplete) break;
    }
    debugPrint('[SPLASH] onboardingComplete=${userProvider.onboardingComplete} waited=${waited}ms');

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, a1, a2) =>
            userProvider.onboardingComplete ? const MainShell() : const OnboardingScreen(),
        transitionsBuilder: (_, anim, a2, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: FadeTransition(
        opacity: _fade,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Sail icon
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(40),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.sailing, size: 60, color: Colors.white),
              ),
              const SizedBox(height: 24),
              const Text(
                '扬帆健康',
                style: TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 8,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '精神疾病康复伴侣',
                style: TextStyle(fontSize: 16, color: Colors.white70, letterSpacing: 2),
              ),
              const SizedBox(height: 60),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: Text(
                  '"$_quote"',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.white,
                    fontStyle: FontStyle.italic,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
