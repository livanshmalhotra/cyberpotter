import '../models/institute.dart';
import 'text_match.dart';

/// One suggestion in the institute dropdown.
class InstituteSuggestion {
  const InstituteSuggestion({required this.placeId, required this.name, required this.city, required this.category});
  final String placeId;
  final String name;
  final String city;
  final InstituteCategory category;

  Institute toInstitute() => Institute(category: category, name: name, city: city, placeId: placeId);
}

/// Institute autocomplete.
///
/// In production this calls our backend (`GET /v1/institutes/suggest`), which
/// proxies Google Places Autocomplete (New) restricted to India and to the
/// place types for the category, with a session token and a Redis cache. The
/// API key never ships in the app.
abstract class InstituteSearch {
  /// Minimum letters before we search, to keep Places calls (and cost) down.
  static const minQueryLength = 3;

  Future<List<InstituteSuggestion>> suggest(String query, InstituteCategory category);
}

/// Offline stand-in that searches a sample list of Indian institutes, with
/// the same typo tolerance as the rest of the app ("jadavpr" finds Jadavpur).
class DemoInstituteSearch implements InstituteSearch {
  const DemoInstituteSearch();

  @override
  Future<List<InstituteSuggestion>> suggest(String query, InstituteCategory category) async => search(query, category);

  /// Synchronous search, exposed for tests.
  List<InstituteSuggestion> search(String query, InstituteCategory category, {int limit = 5}) {
    final q = normalizeText(query);
    final terms = q.split(' ').where((t) => t.isNotEmpty).toList();
    if (q.length < InstituteSearch.minQueryLength || terms.isEmpty) return const [];

    final scored = <(int, InstituteSuggestion)>[];
    for (var i = 0; i < _sample.length; i++) {
      final (cat, name, city, aliases) = _sample[i];
      if (cat != category) continue;
      final words = normalizeText('$name $city $aliases').split(' ');
      var score = 0;
      var allMatched = true;
      for (final t in terms) {
        var best = 0;
        for (final w in words) {
          if (w == t) {
            best = 3;
            break;
          } else if (w.startsWith(t)) {
            if (best < 2) best = 2;
          } else if (best < 1 && fuzzyEquals(t, w)) {
            best = 1;
          }
        }
        if (best == 0) {
          allMatched = false;
          break;
        }
        score += best;
      }
      if (!allMatched) continue;
      if (normalizeText(name).startsWith(q)) score += 2;
      scored.add((score, InstituteSuggestion(placeId: 'demo-place-$i', name: name, city: city, category: cat)));
    }
    scored.sort((a, b) {
      final byScore = b.$1.compareTo(a.$1);
      return byScore != 0 ? byScore : a.$2.name.compareTo(b.$2.name);
    });
    return scored.take(limit).map((e) => e.$2).toList();
  }
}

const _s = InstituteCategory.school,
    _c = InstituteCategory.college,
    _k = InstituteCategory.coaching,
    _w = InstituteCategory.work;

/// (category, name, city, common short names)
const _sample = <(InstituteCategory, String, String, String)>[
  (_s, 'Delhi Public School, R.K. Puram', 'New Delhi', 'dps'),
  (_s, 'Delhi Public School, Bangalore East', 'Bengaluru', 'dps'),
  (_s, 'Delhi Public School, Ruby Park', 'Kolkata', 'dps'),
  (_s, 'Kendriya Vidyalaya No. 1, Jalahalli', 'Bengaluru', 'kv'),
  (_s, 'Kendriya Vidyalaya, IIT Powai', 'Mumbai', 'kv'),
  (_s, 'Kendriya Vidyalaya, Gachibowli', 'Hyderabad', 'kv'),
  (_s, 'Modern School, Barakhamba Road', 'New Delhi', ''),
  (_s, 'Sanskriti School', 'New Delhi', ''),
  (_s, 'The Doon School', 'Dehradun', ''),
  (_s, 'La Martiniere for Boys', 'Kolkata', ''),
  (_s, "St. Xavier's High School, Fort", 'Mumbai', 'xaviers'),
  (_s, "Bishop Cotton Boys' School", 'Bengaluru', ''),
  (_s, 'Ryan International School, Malad', 'Mumbai', ''),
  (_s, 'DAV Public School, Aundh', 'Pune', 'dav'),
  (_s, 'DAV Boys Senior Secondary School, Gopalapuram', 'Chennai', 'dav'),
  (_s, 'Jawahar Navodaya Vidyalaya, Mohali', 'Mohali', 'jnv navodaya'),
  (_s, 'The Hyderabad Public School, Begumpet', 'Hyderabad', 'hps'),
  (_s, 'Loreto Convent School', 'Lucknow', ''),
  (_c, 'Indian Institute of Technology Bombay', 'Mumbai', 'iit iitb'),
  (_c, 'Indian Institute of Technology Delhi', 'New Delhi', 'iit iitd'),
  (_c, 'Indian Institute of Technology Madras', 'Chennai', 'iit iitm'),
  (_c, "St. Stephen's College, University of Delhi", 'New Delhi', 'du stephens'),
  (_c, 'Hindu College, University of Delhi', 'New Delhi', 'du'),
  (_c, 'Lady Shri Ram College for Women', 'New Delhi', 'lsr du'),
  (_c, 'Christ University', 'Bengaluru', ''),
  (_c, 'Loyola College', 'Chennai', ''),
  (_c, 'Fergusson College', 'Pune', ''),
  (_c, 'Jadavpur University', 'Kolkata', 'ju'),
  (_c, 'Banaras Hindu University', 'Varanasi', 'bhu'),
  (_c, 'Jawaharlal Nehru University', 'New Delhi', 'jnu'),
  (_c, 'Birla Institute of Technology and Science, Pilani', 'Pilani', 'bits'),
  (_c, 'National Institute of Technology, Tiruchirappalli', 'Tiruchirappalli', 'nit trichy'),
  (_c, 'Anna University', 'Chennai', ''),
  (_c, 'University of Hyderabad', 'Hyderabad', 'uoh'),
  (_c, 'Amity University', 'Noida', ''),
  (_c, 'Symbiosis International University', 'Pune', ''),
  (_k, 'Allen Career Institute', 'Kota', ''),
  (_k, 'Allen Career Institute, Kalu Sarai', 'New Delhi', ''),
  (_k, 'Aakash Institute, Janakpuri', 'New Delhi', ''),
  (_k, 'FIITJEE, Kalu Sarai', 'New Delhi', ''),
  (_k, 'Resonance Eduventures', 'Kota', ''),
  (_k, 'Vajiram and Ravi', 'New Delhi', 'upsc ias'),
  (_k, 'Vision IAS, Mukherjee Nagar', 'New Delhi', 'upsc ias'),
  (_k, 'T.I.M.E., Ameerpet', 'Hyderabad', 'time'),
  (_k, 'Career Launcher, Laxmi Nagar', 'New Delhi', 'cl'),
  (_w, 'Infosys, Electronics City', 'Bengaluru', ''),
  (_w, 'Tata Consultancy Services, Siruseri', 'Chennai', 'tcs'),
  (_w, 'Wipro, Sarjapur Road', 'Bengaluru', ''),
  (_w, 'HCLTech, Sector 126', 'Noida', 'hcl'),
  (_w, 'Reliance Corporate Park', 'Navi Mumbai', 'ril'),
  (_w, 'All India Institute of Medical Sciences', 'New Delhi', 'aiims'),
];
