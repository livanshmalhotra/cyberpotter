/// Who the user is. Used only to pick relevant content; never shown publicly.
enum UserType {
  student('Student', 'At school or college'),
  youngAdult('Young adult', 'Working, studying or just starting out'),
  parent('Parent or guardian', 'Keeping my family safe online'),
  teacher('Teacher', 'Helping students stay safe'),
  senior('Senior citizen', 'Clear, simple guidance'),
  general('General user', 'I just want to stay safe online');

  const UserType(this.label, this.description);
  final String label;
  final String description;
}

/// Age bands. The brief asks for bands instead of a date of birth.
enum AgeBand {
  a8to10('8–10'),
  a11to13('11–13'),
  a14to15('14–15'),
  a16to18('16–18'),
  a19to25('19–25'),
  a26to40('26–40'),
  a41to55('41–55'),
  a55plus('55+');

  const AgeBand(this.label);
  final String label;

  /// Under-18 bands need guardian awareness (DPDP Act).
  bool get isMinor => index <= AgeBand.a16to18.index;
}

enum NotificationFrequency {
  daily('Daily', 'A short safety update every day'),
  fewDays('Every few days', 'A few updates each week'),
  weekly('Weekly', 'One weekly round-up'),
  importantOnly('Important only', 'Only urgent scam alerts'),
  off('Off', 'No notifications. You can still check alerts in the app.');

  const NotificationFrequency(this.label, this.description);
  final String label;
  final String description;
}

/// Languages supported by the architecture. Content that has not been
/// translated yet falls back to English with a clear notice.
enum AppLanguage {
  en('English', 'English'),
  hi('हिन्दी', 'Hindi'),
  bn('বাংলা', 'Bengali'),
  mr('मराठी', 'Marathi'),
  ta('தமிழ்', 'Tamil'),
  te('తెలుగు', 'Telugu'),
  kn('ಕನ್ನಡ', 'Kannada'),
  gu('ગુજરાતી', 'Gujarati');

  const AppLanguage(this.nativeName, this.englishName);
  final String nativeName;
  final String englishName;

  String get code => name;

  static AppLanguage fromCode(String code) =>
      AppLanguage.values.firstWhere((l) => l.code == code, orElse: () => AppLanguage.en);
}
