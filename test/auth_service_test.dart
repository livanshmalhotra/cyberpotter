import 'dart:math';

import 'package:cyber_potter/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late AuthService auth;

  setUp(() {
    now = DateTime(2026, 12, 1, 10);
    auth = AuthService(clock: () => now, random: Random(1));
  });

  group('phone validation', () {
    test('accepts Indian mobile numbers in common formats', () {
      expect(AuthService.normalize('9876543210'), '9876543210');
      expect(AuthService.normalize('+91 98765 43210'), '9876543210');
      expect(AuthService.normalize('09876543210'), '9876543210');
      expect(AuthService.normalize('919876543210'), '9876543210');
    });

    test('rejects invalid numbers with a plain-language reason', () {
      expect(auth.validatePhone(''), contains('10-digit'));
      expect(auth.validatePhone('98765'), contains('too short'));
      expect(auth.validatePhone('1234567890'), contains('start with 6, 7, 8 or 9'));
      expect(auth.validatePhone('9876543210'), isNull);
    });

    test('masks the number', () {
      expect(AuthService.mask('9876543210'), '+91 98••• ••210');
    });
  });

  group('OTP', () {
    test('correct code verifies once', () {
      final c = auth.requestOtp('9876543210');
      expect(auth.verify(c.code), '9876543210');
      expect(() => auth.verify(c.code), throwsA(isA<OtpError>()));
    });

    test('wrong code reports attempts left, then locks', () {
      final c = auth.requestOtp('9876543210');
      final wrong = c.code == '000000' ? '111111' : '000000';
      for (var i = 0; i < AuthService.maxAttempts - 1; i++) {
        expect(
            () => auth.verify(wrong), throwsA(isA<OtpError>().having((e) => e.message, 'message', contains('left'))));
      }
      expect(
          () => auth.verify(wrong), throwsA(isA<OtpError>().having((e) => e.message, 'message', contains('Too many'))));
      expect(() => auth.verify(c.code), throwsA(isA<OtpError>()));
    });

    test('code expires', () {
      final c = auth.requestOtp('9876543210');
      now = now.add(AuthService.validity + const Duration(seconds: 1));
      expect(
          () => auth.verify(c.code), throwsA(isA<OtpError>().having((e) => e.message, 'message', contains('expired'))));
    });

    test('resend has a cooldown, and the old code stops working', () {
      final first = auth.requestOtp('9876543210');
      expect(() => auth.resend(), throwsA(isA<OtpError>()));
      now = now.add(AuthService.resendCooldown);
      final second = auth.resend();
      if (first.code != second.code) {
        expect(() => auth.verify(first.code), throwsA(isA<OtpError>()));
      }
      expect(auth.verify(second.code), '9876543210');
    });

    test('rate limits code requests', () {
      for (var i = 0; i < AuthService.maxSendsPerWindow; i++) {
        auth.requestOtp('9876543210');
        now = now.add(AuthService.resendCooldown);
      }
      expect(
        () => auth.requestOtp('9876543210'),
        throwsA(isA<OtpError>().having((e) => e.message, 'message', contains('15 minutes'))),
      );
    });
  });
}
