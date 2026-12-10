import 'dart:math';

import '../models/institute.dart';
import 'api_client.dart';
import 'institute_search.dart';

/// Institute suggestions from our server (`GET /v1/institutes/suggest`), which
/// asks Google Places. One random session token per search keeps Google's
/// billing per search rather than per letter typed.
class ApiInstituteSearch implements InstituteSearch {
  ApiInstituteSearch(this.api);
  final ApiClient api;
  String _session = _newSession();
  DateTime _sessionStarted = DateTime.now();

  static String _newSession() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  @override
  Future<List<InstituteSuggestion>> suggest(String query, InstituteCategory category) async {
    if (query.trim().length < InstituteSearch.minQueryLength) return const [];
    if (DateTime.now().difference(_sessionStarted) > const Duration(minutes: 3)) {
      _session = _newSession();
      _sessionStarted = DateTime.now();
    }
    try {
      final body = await api.get('/v1/institutes/suggest', query: {
        'q': query.trim(),
        'category': category.name,
        'sessionToken': _session,
      });
      return (body['suggestions'] as List)
          .cast<Map<String, dynamic>>()
          .map((s) => InstituteSuggestion(
                placeId: s['placeId'] as String,
                name: s['name'] as String,
                city: s['city'] as String? ?? '',
                category: category,
              ))
          .toList();
    } on ApiException {
      // The picker still offers "Use what you typed", so a failed search isn't a dead end.
      return const [];
    }
  }
}
