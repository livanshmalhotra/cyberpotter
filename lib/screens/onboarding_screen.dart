import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'auth_screens.dart';

class _Slide {
  const _Slide(this.title, this.body, this.icon);
  final String title;
  final String body;
  final IconData icon;
}

const _slides = [
  _Slide(
    'Stop cyberbullying',
    'Learn how to spot, block and report bullying and harassment online, and how to help a friend who is being targeted.',
    Icons.groups_outlined,
  ),
  _Slide(
    'Stay aware of cybercrime',
    'Get simple alerts about new scams before they reach you, explained without the jargon.',
    Icons.campaign_outlined,
  ),
  _Slide(
    'Know how to report',
    'If something goes wrong, get clear next steps and the right official place to report it.',
    Icons.verified_user_outlined,
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  void _finish() {
    context.read<AppState>().completeOnboarding();
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()));
  }

  void _next() {
    if (_page == _slides.length - 1) {
      _finish();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final last = _page == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(CpSpace.s),
                child: TextButton(onPressed: _finish, child: const Text('Skip')),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final s = _slides[i];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: CpSpace.x3),
                    child: Column(
                      children: [
                        const SizedBox(height: CpSpace.xxl),
                        Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(color: cp.blueSoft, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: Container(
                            width: 112,
                            height: 112,
                            decoration: BoxDecoration(color: cp.paper, borderRadius: BorderRadius.circular(32)),
                            child: Icon(s.icon, size: 56, color: cp.navy),
                          ),
                        ),
                        const SizedBox(height: CpSpace.x3),
                        Text(s.title, style: context.text.headlineMedium, textAlign: TextAlign.center),
                        const SizedBox(height: CpSpace.m),
                        Text(
                          s.body,
                          style: context.text.bodyLarge?.copyWith(color: cp.muted),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(CpSpace.xxl),
              child: Column(
                children: [
                  Semantics(
                    label: 'Slide ${_page + 1} of ${_slides.length}',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _slides.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _page ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _page ? cp.navy : cp.border,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CpSpace.xxl),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(onPressed: _next, child: Text(last ? 'Get started' : 'Next')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
