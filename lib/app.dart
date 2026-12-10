import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/splash_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

class CyberPotterApp extends StatelessWidget {
  const CyberPotterApp({super.key});

  @override
  Widget build(BuildContext context) {
    final seniorMode = context.select<AppState, bool>((s) => s.seniorMode);
    final textScale = context.select<AppState, double>((s) => s.effectiveTextScale);

    return MaterialApp(
      title: 'Cyber Potter',
      debugShowCheckedModeBanner: false,
      theme: buildCpTheme(highContrast: seniorMode),
      // Combine the system text size with the in-app setting and Senior
      // Safety Mode.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final system = media.textScaler.scale(16) / 16;
        final factor = (system * textScale).clamp(0.85, 2.2);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(factor)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const SplashScreen(),
    );
  }
}
