import 'package:cyber_potter/screens/auth_screens.dart';
import 'package:cyber_potter/services/auth_service.dart';
import 'package:cyber_potter/services/institute_search.dart';
import 'package:cyber_potter/services/otp_gateway.dart';
import 'package:cyber_potter/state/app_state.dart';
import 'package:cyber_potter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('registration needs a name, an OTP and an institute', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = await AppState.load();
    final auth = AuthService();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: state),
        Provider<OtpGateway>.value(value: DemoOtpGateway(auth)),
        Provider<InstituteSearch>(create: (_) => const DemoInstituteSearch()),
      ],
      child: MaterialApp(theme: ThemeData(extensions: const [CpPalette.standard]), home: const PhoneScreen()),
    ));

    final fields = find.byType(TextField);

    // No name: blocked.
    await tester.enterText(fields.at(1), '9876543210');
    await tester.tap(find.text('Get OTP'));
    await tester.pump();
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(auth.current, isNull);

    // Name + number: code is sent and the OTP screen greets by first name.
    await tester.enterText(fields.at(0), '  Priya   Sharma ');
    await tester.tap(find.text('Get OTP'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hi Priya, enter the 6-digit code'), findsOneWidget);

    // Correct code signs in with the cleaned name and opens setup.
    await tester.enterText(find.byType(TextField), auth.current!.code);
    await tester.pumpAndSettle();
    expect(state.isSignedIn, isTrue);
    expect(state.name, 'Priya Sharma');
    expect(find.text('Step 1 of 5'), findsOneWidget);

    // Language → user type (Student) → institute step.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student'));
    await tester.pump();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Where do you study or work?'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    FilledButton next() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Next'));
    expect(next().onPressed, isNull);

    // Student pre-selects School; search and pick a suggestion.
    await tester.enterText(find.byType(TextField), 'dps');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('powered by Google'), findsOneWidget);
    await tester.tap(find.text('New Delhi, India'));
    await tester.pumpAndSettle();
    expect(find.text('Delhi Public School, R.K. Puram'), findsOneWidget);
    expect(next().onPressed, isNotNull);

    // Through age and preferences to the end of setup.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Your age group'), findsOneWidget);
  });
}
