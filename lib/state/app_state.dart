import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/content_repository.dart';
import '../models/enums.dart';
import '../models/expert_request.dart';
import '../models/institute.dart';

/// Session, profile and preferences, saved on the device.
///
/// Data minimisation (DPDP Act): registration asks for a name, a mobile
/// number (kept masked on the device) and an institute. No email, photo or
/// date of birth is ever collected.
class AppState extends ChangeNotifier {
  AppState._(this._prefs);

  final SharedPreferences _prefs;

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppState._(prefs).._read();
  }

  // Flow
  bool onboarded = false;
  bool setupDone = false;

  // Session
  bool isGuest = true;
  String? maskedPhone;

  // Profile (registered only). Name and institute are required at registration.
  String? name;
  Institute? institute;
  UserType? userType;
  AgeBand? ageBand;
  bool guardianConsent = false;
  String avatar = '🦉';
  int avatarColor = 0;

  // Preferences (guests too)
  String language = 'en';
  NotificationFrequency notifications = NotificationFrequency.importantOnly;
  bool seniorMode = false;
  double textScale = 1.0;

  List<ExpertRequest> requests = [];

  bool get isSignedIn => !isGuest && maskedPhone != null;

  String? get firstName {
    final n = name?.trim();
    if (n == null || n.isEmpty) return null;
    return n.split(' ').first;
  }

  double get effectiveTextScale => textScale * (seniorMode ? 1.2 : 1.0);

  AppLanguage get appLanguage => AppLanguage.fromCode(language);

  Viewer get viewer => isSignedIn ? Viewer(userType: userType, ageBand: ageBand) : const Viewer.guest();

  // ── Flow ──────────────────────────────────────────────

  void completeOnboarding() => _update(() => onboarded = true);

  void continueAsGuest() => _update(() {
        isGuest = true;
        maskedPhone = null;
      });

  void signIn(String masked, {required String name}) => _update(() {
        isGuest = false;
        maskedPhone = masked;
        this.name = name;
      });

  void completeSetup({
    required String language,
    UserType? userType,
    Institute? institute,
    AgeBand? ageBand,
    bool guardianConsent = false,
    required NotificationFrequency notifications,
    required bool seniorMode,
  }) =>
      _update(() {
        this.language = language;
        if (isSignedIn) {
          this.userType = userType;
          if (institute != null) this.institute = institute;
          this.ageBand = ageBand;
          this.guardianConsent = guardianConsent;
        }
        this.notifications = notifications;
        this.seniorMode = seniorMode;
        setupDone = true;
      });

  /// A returning user signed in on this phone: restore what the server has
  /// and skip setup.
  void restoreProfile({
    required UserType? userType,
    required AgeBand? ageBand,
    required Institute? institute,
    required String language,
    required NotificationFrequency? notifications,
    required bool seniorMode,
    required double textScale,
    required bool guardianConsent,
  }) =>
      _update(() {
        this.userType = userType;
        this.ageBand = ageBand;
        if (institute != null) this.institute = institute;
        this.language = language;
        if (notifications != null) this.notifications = notifications;
        this.seniorMode = seniorMode;
        this.textScale = textScale;
        this.guardianConsent = guardianConsent;
        setupDone = true;
      });

  /// Signing out keeps device preferences (language, accessibility) so basic
  /// help still works the way the person set it up.
  void signOut() => _update(() {
        isGuest = true;
        maskedPhone = null;
        name = null;
        institute = null;
        userType = null;
        ageBand = null;
        guardianConsent = false;
      });

  Future<void> deleteAccount() async {
    await _prefs.clear();
    onboarded = false;
    setupDone = false;
    isGuest = true;
    maskedPhone = null;
    name = null;
    institute = null;
    userType = null;
    ageBand = null;
    guardianConsent = false;
    avatar = '🦉';
    avatarColor = 0;
    language = 'en';
    notifications = NotificationFrequency.importantOnly;
    seniorMode = false;
    textScale = 1.0;
    requests = [];
    notifyListeners();
  }

  // ── Preferences ───────────────────────────────────────

  void setLanguage(String code) => _update(() => language = code);
  void setUserType(UserType? type) => _update(() => userType = type);
  void setName(String value) => _update(() => name = value);
  void setInstitute(Institute value) => _update(() => institute = value);
  void setAgeBand(AgeBand? band) => _update(() => ageBand = band);
  void setNotifications(NotificationFrequency f) => _update(() => notifications = f);
  void setSeniorMode(bool on) => _update(() => seniorMode = on);
  void setTextScale(double scale) => _update(() => textScale = scale.clamp(0.9, 1.4));
  void setAvatar(String emoji, int color) => _update(() {
        avatar = emoji;
        avatarColor = color;
      });

  // ── Expert requests ───────────────────────────────────

  ExpertRequest addRequest({
    required String issueType,
    required String description,
    required ContactMethod contact,
  }) {
    final request = ExpertRequest(
      ref: 'CP-${1000 + Random().nextInt(9000)}',
      name: name,
      issueType: issueType,
      description: description,
      contact: contact,
      createdAt: DateTime.now(),
    );
    _update(() => requests = [request, ...requests]);
    return request;
  }

  // ── Persistence ───────────────────────────────────────

  void _update(VoidCallback change) {
    change();
    _persist();
    notifyListeners();
  }

  void _read() {
    final p = _prefs;
    onboarded = p.getBool('onboarded') ?? false;
    setupDone = p.getBool('setupDone') ?? false;
    isGuest = p.getBool('isGuest') ?? true;
    maskedPhone = p.getString('maskedPhone');
    name = p.getString('name');
    institute = _readInstitute(p.getString('institute'));
    userType = UserType.values.asNameMap()[p.getString('userType')];
    ageBand = AgeBand.values.asNameMap()[p.getString('ageBand')];
    guardianConsent = p.getBool('guardianConsent') ?? false;
    avatar = p.getString('avatar') ?? '🦉';
    avatarColor = p.getInt('avatarColor') ?? 0;
    language = p.getString('language') ?? 'en';
    notifications =
        NotificationFrequency.values.asNameMap()[p.getString('notifications')] ?? NotificationFrequency.importantOnly;
    seniorMode = p.getBool('seniorMode') ?? false;
    textScale = p.getDouble('textScale') ?? 1.0;
    requests = (p.getStringList('requests') ?? [])
        .map((s) {
          try {
            return ExpertRequest.fromJson(jsonDecode(s) as Map<String, dynamic>);
          } catch (_) {
            return null;
          }
        })
        .whereType<ExpertRequest>()
        .toList();
  }

  void _persist() {
    final p = _prefs;
    p.setBool('onboarded', onboarded);
    p.setBool('setupDone', setupDone);
    p.setBool('isGuest', isGuest);
    _setOrRemove('maskedPhone', maskedPhone);
    _setOrRemove('name', name);
    _setOrRemove('institute', institute == null ? null : jsonEncode(institute!.toJson()));
    _setOrRemove('userType', userType?.name);
    _setOrRemove('ageBand', ageBand?.name);
    p.setBool('guardianConsent', guardianConsent);
    p.setString('avatar', avatar);
    p.setInt('avatarColor', avatarColor);
    p.setString('language', language);
    p.setString('notifications', notifications.name);
    p.setBool('seniorMode', seniorMode);
    p.setDouble('textScale', textScale);
    p.setStringList('requests', requests.map((r) => jsonEncode(r.toJson())).toList());
  }

  static Institute? _readInstitute(String? raw) {
    if (raw == null) return null;
    try {
      return Institute.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  void _setOrRemove(String key, String? value) {
    if (value == null) {
      _prefs.remove(key);
    } else {
      _prefs.setString(key, value);
    }
  }
}
