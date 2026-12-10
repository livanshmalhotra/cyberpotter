import 'enums.dart';

/// The kind of institute a registered user belongs to. Each category maps
/// to Google Places types on the server (school, university, etc.).
enum InstituteCategory {
  school('School', 'Search for your school'),
  college('College or university', 'Search for your college or university'),
  coaching('Coaching institute', 'Search for your coaching institute'),
  work('Workplace', 'Search for your company or office');

  const InstituteCategory(this.label, this.searchHint);
  final String label;
  final String searchHint;

  /// A sensible first guess from the user type, so most people need one tap less.
  static InstituteCategory? suggestedFor(UserType? type) => switch (type) {
        UserType.student || UserType.teacher => InstituteCategory.school,
        UserType.youngAdult => InstituteCategory.college,
        _ => null,
      };
}

/// The institute a registered user chose. Required at registration.
class Institute {
  const Institute({
    required this.category,
    required this.name,
    this.city,
    this.placeId,
    this.custom = false,
  });

  final InstituteCategory category;
  final String name;
  final String? city;

  /// Google Place ID when picked from suggestions; null when typed by hand.
  final String? placeId;

  /// True when the user saved what they typed because it wasn't listed.
  final bool custom;

  Map<String, Object?> toJson() => {
        'category': category.name,
        'name': name,
        'city': city,
        'placeId': placeId,
        'custom': custom,
      };

  static Institute? fromJson(Map<String, dynamic> json) {
    final category = InstituteCategory.values.asNameMap()[json['category']];
    final name = json['name'];
    if (category == null || name is! String || name.trim().isEmpty) return null;
    return Institute(
      category: category,
      name: name,
      city: json['city'] as String?,
      placeId: json['placeId'] as String?,
      custom: json['custom'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Institute && other.category == category && other.name == name && other.placeId == placeId;

  @override
  int get hashCode => Object.hash(category, name, placeId);
}
