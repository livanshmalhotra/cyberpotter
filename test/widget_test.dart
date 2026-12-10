import 'package:cyber_potter/theme/app_theme.dart';
import 'package:cyber_potter/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Widget tests use a plain theme with the Cyber Potter palette so they
/// don't need to download Google Fonts.
Widget _wrap(Widget child) => MaterialApp(
      theme: ThemeData(extensions: const [CpPalette.standard]),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  testWidgets('OptionTile shows its state and responds to taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(OptionTile(
      label: 'Student',
      description: 'At school or college',
      selected: true,
      onTap: () => taps++,
    )));

    expect(find.text('Student'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tester.tap(find.text('Student'));
    expect(taps, 1);
  });

  testWidgets('EmptyState renders its actions', (tester) async {
    await tester.pumpWidget(_wrap(EmptyState(
      icon: Icons.search_off_rounded,
      title: 'No results',
      message: 'Try simpler words.',
      actions: [FilledButton(onPressed: () {}, child: const Text('Ask the chatbot'))],
    )));

    expect(find.text('No results'), findsOneWidget);
    expect(find.text('Ask the chatbot'), findsOneWidget);
  });

  test('timeAgo uses plain words', () {
    final now = DateTime(2026, 12, 10);
    expect(timeAgo(now.subtract(const Duration(days: 1)), now), 'yesterday');
    expect(timeAgo(now.subtract(const Duration(days: 3)), now), '3 days ago');
    expect(timeAgo(now.subtract(const Duration(days: 14)), now), '2 weeks ago');
  });
}
