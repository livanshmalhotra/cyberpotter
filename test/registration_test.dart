import 'package:cyber_potter/models/enums.dart';
import 'package:cyber_potter/models/expert_request.dart';
import 'package:cyber_potter/models/institute.dart';
import 'package:cyber_potter/services/auth_service.dart';
import 'package:cyber_potter/services/institute_search.dart';
import 'package:cyber_potter/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('name validation', () {
    test('accepts names in Indian scripts and common punctuation', () {
      expect(AuthService.validateName('Priya Sharma'), isNull);
      expect(AuthService.validateName("  D'Souza   Anil  "), isNull);
      expect(AuthService.validateName('प्रिया शर्मा'), isNull);
      expect(AuthService.validateName('R. K. Iyer-Menon'), isNull);
      expect(AuthService.cleanName('  Priya    Sharma '), 'Priya Sharma');
    });

    test('rejects empty, too short or non-letter names', () {
      expect(AuthService.validateName('   '), 'Enter your name.');
      expect(AuthService.validateName('P'), contains('at least 2'));
      expect(AuthService.validateName('12345'), contains('letters'));
      expect(AuthService.validateName('Priya_99'), contains('letters'));
      expect(AuthService.validateName('a' * 51), contains('under 50'));
    });
  });

  group('institute search (demo stand-in for Google Places)', () {
    const search = DemoInstituteSearch();

    test('needs 3 letters and stays inside the category', () {
      expect(search.search('dp', InstituteCategory.school), isEmpty);
      final dps = search.search('dps', InstituteCategory.school);
      expect(dps.length, 3);
      expect(dps.every((s) => s.name.startsWith('Delhi Public School')), isTrue);
      expect(search.search('dps', InstituteCategory.college), isEmpty);
    });

    test('tolerates typos and matches city names', () {
      expect(search.search('jadavpr', InstituteCategory.college).first.name, 'Jadavpur University');
      expect(search.search('kendriya mumbai', InstituteCategory.school).single.name, contains('Powai'));
    });

    test('suggests a category from the user type', () {
      expect(InstituteCategory.suggestedFor(UserType.student), InstituteCategory.school);
      expect(InstituteCategory.suggestedFor(UserType.youngAdult), InstituteCategory.college);
      expect(InstituteCategory.suggestedFor(UserType.parent), isNull);
    });
  });

  group('AppState registration', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('stores name and institute, and clears them on sign-out', () async {
      final s = await AppState.load();
      s.signIn('+91 98••• ••210', name: 'Priya Sharma');
      s.completeSetup(
        language: 'en',
        userType: UserType.student,
        institute: const Institute(category: InstituteCategory.school, name: 'Sanskriti School', city: 'New Delhi'),
        ageBand: AgeBand.a19to25,
        notifications: NotificationFrequency.weekly,
        seniorMode: false,
      );
      expect(s.firstName, 'Priya');

      final reloaded = await AppState.load();
      expect(reloaded.name, 'Priya Sharma');
      expect(reloaded.institute?.name, 'Sanskriti School');
      expect(reloaded.institute?.category, InstituteCategory.school);

      final request = reloaded.addRequest(issueType: 'Scam', description: 'x' * 30, contact: ContactMethod.inApp);
      expect(request.name, 'Priya Sharma');

      reloaded.signOut();
      expect(reloaded.name, isNull);
      expect(reloaded.institute, isNull);
      expect((await AppState.load()).name, isNull);
    });
  });
}
