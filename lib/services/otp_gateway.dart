import '../models/enums.dart';
import '../models/institute.dart';
import 'api_client.dart';
import 'auth_service.dart';

/// The code was sent.
class OtpSent {
  const OtpSent({required this.maskedPhone, required this.resendInSec, this.demoCode});
  final String maskedPhone;
  final int resendInSec;

  /// Shown on screen when no SMS is really sent (demo, or a development server).
  final String? demoCode;
}

/// The profile the server already has, for someone signing in again.
class RemoteProfile {
  const RemoteProfile({
    required this.name,
    required this.maskedPhone,
    required this.setupComplete,
    this.userType,
    this.ageBand,
    this.institute,
    required this.language,
    this.notifications,
    required this.seniorMode,
    required this.textScale,
    required this.guardianConsent,
  });

  final String name;
  final String maskedPhone;
  final bool setupComplete;
  final UserType? userType;
  final AgeBand? ageBand;
  final Institute? institute;
  final String language;
  final NotificationFrequency? notifications;
  final bool seniorMode;
  final double textScale;
  final bool guardianConsent;

  factory RemoteProfile.fromJson(Map<String, dynamic> j) {
    final inst = j['institute'] as Map<String, dynamic>?;
    final category = InstituteCategory.values.asNameMap()[inst?['category']];
    return RemoteProfile(
      name: j['name'] as String? ?? '',
      maskedPhone: j['phoneMasked'] as String? ?? '',
      setupComplete: j['setupComplete'] as bool? ?? false,
      userType: UserType.values.asNameMap()[j['userType']],
      ageBand: AgeBand.values.asNameMap()[j['ageBand']],
      institute: inst == null || category == null
          ? null
          : Institute(
              category: category,
              name: inst['name'] as String,
              city: inst['city'] as String?,
              placeId: inst['placeId'] as String?,
              custom: inst['custom'] as bool? ?? false,
            ),
      language: j['language'] as String? ?? 'en',
      notifications: NotificationFrequency.values.asNameMap()[j['notifFrequency']],
      seniorMode: j['seniorMode'] as bool? ?? false,
      textScale: (j['textScale'] as num?)?.toDouble() ?? 1.0,
      guardianConsent: (j['guardianConsent'] as Map<String, dynamic>?)?['status'] == 'confirmed',
    );
  }
}

class SignedIn {
  const SignedIn({required this.maskedPhone, required this.name, this.profile});
  final String maskedPhone;
  final String name;

  /// Null in demo mode. For a returning user with setup done, the app can
  /// skip setup and restore their profile.
  final RemoteProfile? profile;
}

/// Sign-in with a one-time code. [DemoOtpGateway] makes codes on the phone;
/// [ApiOtpGateway] asks the Cyber Potter server, which sends a real SMS.
/// Both throw [OtpError] with a message ready to show.
abstract class OtpGateway {
  DateTime? _sentAt;
  int _resendInSec = 0;

  bool get usesServer;

  Duration get resendAvailableIn {
    final sent = _sentAt;
    if (sent == null) return Duration.zero;
    final left = Duration(seconds: _resendInSec) - DateTime.now().difference(sent);
    return left.isNegative ? Duration.zero : left;
  }

  OtpSent _remember(OtpSent sent) {
    _sentAt = DateTime.now();
    _resendInSec = sent.resendInSec;
    return sent;
  }

  Future<OtpSent> request(String phone);
  Future<OtpSent> resend();
  Future<SignedIn> verify(String code, {required String name});
}

class DemoOtpGateway extends OtpGateway {
  DemoOtpGateway([AuthService? auth]) : auth = auth ?? AuthService();
  final AuthService auth;

  @override
  bool get usesServer => false;

  OtpSent _sent(OtpChallenge c) => _remember(OtpSent(
        maskedPhone: auth.maskedPhone,
        resendInSec: AuthService.resendCooldown.inSeconds,
        demoCode: c.code,
      ));

  @override
  Future<OtpSent> request(String phone) async => _sent(auth.requestOtp(phone));

  @override
  Future<OtpSent> resend() async => _sent(auth.resend());

  @override
  Future<SignedIn> verify(String code, {required String name}) async {
    final phone = auth.verify(code);
    return SignedIn(maskedPhone: AuthService.mask(phone), name: name);
  }
}

class ApiOtpGateway extends OtpGateway {
  ApiOtpGateway(this.api);
  final ApiClient api;
  String? _phone;

  @override
  bool get usesServer => true;

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on ApiException catch (e) {
      throw OtpError(e.message);
    }
  }

  @override
  Future<OtpSent> request(String phone) => _call(() async {
        final body = await api.post('/v1/auth/otp/request', {'phone': phone});
        _phone = phone;
        return _remember(OtpSent(
          maskedPhone: body['phoneMasked'] as String,
          resendInSec: body['resendInSec'] as int? ?? 30,
          demoCode: body['devCode'] as String?,
        ));
      });

  @override
  Future<OtpSent> resend() {
    final phone = _phone;
    if (phone == null) throw const OtpError('Enter your mobile number first.');
    return request(phone);
  }

  @override
  Future<SignedIn> verify(String code, {required String name}) => _call(() async {
        final phone = _phone;
        if (phone == null) throw const OtpError('Ask for a code first.');
        final deviceId = await api.deviceId;
        final body = await api.post('/v1/auth/otp/verify', {
          'phone': phone,
          'code': code,
          'name': name,
          if (deviceId != null) 'deviceId': deviceId,
        });
        await api.saveTokens(body);
        final profile = RemoteProfile.fromJson(body['user'] as Map<String, dynamic>);
        return SignedIn(maskedPhone: profile.maskedPhone, name: profile.name, profile: profile);
      });
}
