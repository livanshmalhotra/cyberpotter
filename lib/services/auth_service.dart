import 'dart:math';

/// A plain-language error to show the user as-is.
class OtpError implements Exception {
  const OtpError(this.message);
  final String message;

  @override
  String toString() => message;
}

class OtpChallenge {
  OtpChallenge({required this.phone, required this.code, required this.sentAt, required this.expiresAt});

  final String phone;

  /// Only exposed so the demo build can show it on screen. A real backend
  /// sends it by SMS and nobody, including admins, can ever read it.
  final String code;
  final DateTime sentAt;
  final DateTime expiresAt;
  int failedAttempts = 0;
  bool used = false;
}

/// Mobile + OTP sign-in, implementing the brief's acceptance criteria
/// (India country code, validation, rate limits, resend countdown, expiry,
/// attempt caps, old code invalid after resend).
///
/// This demo version generates codes on the device. In production these rules
/// are enforced server-side with a DLT-registered SMS provider.
class AuthService {
  AuthService({DateTime Function()? clock, Random? random})
      : _clock = clock ?? DateTime.now,
        _random = random ?? Random.secure();

  static const codeLength = 6;
  static const validity = Duration(minutes: 5);
  static const resendCooldown = Duration(seconds: 30);
  static const maxAttempts = 5;
  static const maxSendsPerWindow = 4;
  static const sendWindow = Duration(minutes: 15);

  final DateTime Function() _clock;
  final Random _random;
  final List<DateTime> _sends = [];
  OtpChallenge? _current;

  OtpChallenge? get current => _current;

  static const nameMaxLength = 50;
  static final _namePattern = RegExp(r"^\p{L}[\p{L}\p{M} .'\-]*$", unicode: true);

  /// Trims and collapses spaces in a name.
  static String cleanName(String input) => input.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Returns a plain-language error, or null if the name is fine. Accepts
  /// every Indian script, plus spaces, dots, apostrophes and hyphens.
  static String? validateName(String input) {
    final name = cleanName(input);
    if (name.isEmpty) return 'Enter your name.';
    if (name.runes.length < 2) return 'Enter your name (at least 2 letters).';
    if (name.length > nameMaxLength) return 'Keep your name under $nameMaxLength characters.';
    if (!_namePattern.hasMatch(name)) return 'Use letters in your name. Spaces, dots and hyphens are fine.';
    return null;
  }

  /// Returns the 10-digit number, or null if it isn't a valid Indian mobile.
  static String? normalize(String input) {
    var d = input.replaceAll(RegExp(r'[\s\-()]'), '');
    if (d.startsWith('+91')) {
      d = d.substring(3);
    } else if (d.startsWith('91') && d.length == 12) {
      d = d.substring(2);
    } else if (d.startsWith('0') && d.length == 11) {
      d = d.substring(1);
    }
    return RegExp(r'^[6-9]\d{9}$').hasMatch(d) ? d : null;
  }

  static String mask(String phone) => '+91 ${phone.substring(0, 2)}••• ••${phone.substring(7)}';

  String? validatePhone(String input) => phoneError(input);

  /// Returns a plain-language error, or null for a valid Indian mobile.
  static String? phoneError(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return 'Enter your 10-digit mobile number.';
    if (normalize(input) != null) return null;
    if (digits.length < 10) return 'That number looks too short. Indian mobile numbers have 10 digits.';
    return "That doesn't look like an Indian mobile number. It should have 10 digits and start with 6, 7, 8 or 9.";
  }

  String get maskedPhone => _current == null ? '' : mask(_current!.phone);

  OtpChallenge requestOtp(String input) {
    final phone = normalize(input);
    if (phone == null) throw OtpError(validatePhone(input) ?? 'Check your mobile number and try again.');

    final now = _clock();
    final existing = _current;
    if (existing != null && existing.phone == phone && now.difference(existing.sentAt) < resendCooldown) {
      final wait = (resendCooldown - now.difference(existing.sentAt)).inSeconds + 1;
      throw OtpError('Please wait $wait seconds before asking for a new code.');
    }

    _sends.removeWhere((t) => now.difference(t) > sendWindow);
    if (_sends.length >= maxSendsPerWindow) {
      throw const OtpError("You've asked for a lot of codes. Please wait 15 minutes and try again.");
    }

    _sends.add(now);
    // A new challenge replaces the old one, so an older code stops working.
    return _current = OtpChallenge(
      phone: phone,
      code: List.generate(codeLength, (_) => _random.nextInt(10)).join(),
      sentAt: now,
      expiresAt: now.add(validity),
    );
  }

  OtpChallenge resend() {
    final c = _current;
    if (c == null) throw const OtpError('Enter your mobile number first.');
    return requestOtp(c.phone);
  }

  Duration get resendAvailableIn {
    final c = _current;
    if (c == null) return Duration.zero;
    final left = resendCooldown - _clock().difference(c.sentAt);
    return left.isNegative ? Duration.zero : left;
  }

  /// Returns the verified 10-digit phone number.
  String verify(String input) {
    final c = _current;
    if (c == null || c.used) throw const OtpError('Ask for a code first.');
    if (c.failedAttempts >= maxAttempts) throw const OtpError('Too many wrong tries. Ask for a new code.');
    if (_clock().isAfter(c.expiresAt)) {
      throw const OtpError('That code has expired. Tap "Resend code" to get a new one.');
    }

    final code = input.replaceAll(RegExp(r'\D'), '');
    if (code.length != codeLength) throw const OtpError('Enter all 6 digits of the code.');

    if (code != c.code) {
      c.failedAttempts++;
      final left = maxAttempts - c.failedAttempts;
      if (left <= 0) throw const OtpError('Too many wrong tries. Ask for a new code.');
      throw OtpError("That code doesn't match. Check it and try again ($left ${left == 1 ? 'try' : 'tries'} left).");
    }

    c.used = true;
    return c.phone;
  }
}
