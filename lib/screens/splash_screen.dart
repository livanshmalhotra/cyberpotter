import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'auth_screens.dart';
import 'onboarding_screen.dart';
import 'shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1400), _route);
  }

  /// First-time users go to onboarding; returning users go straight home.
  /// The splash never waits on the network, so it can't get stuck.
  void _route() {
    if (!mounted) return;
    final state = context.read<AppState>();
    final Widget next = !state.onboarded
        ? const OnboardingScreen()
        : !state.setupDone
            ? const WelcomeScreen()
            : const AppShell();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) => next,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CpLogo(size: 92),
            const SizedBox(height: CpSpace.xxl),
            Text('Cyber Potter', style: context.text.displaySmall),
            const SizedBox(height: CpSpace.s),
            Text('Your cyber-safety companion', style: context.text.bodyLarge?.copyWith(color: cp.muted)),
            const SizedBox(height: CpSpace.x3),
            SizedBox(
              width: 120,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: const LinearProgressIndicator(minHeight: 4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
