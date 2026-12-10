import '../data/topics.dart';
import '../models/content.dart';
import 'text_match.dart';

class SearchResult {
  const SearchResult.item(ContentItem this.item, this.score) : topic = null;
  const SearchResult.topic(Topic this.topic, this.score) : item = null;

  final ContentItem? item;
  final Topic? topic;
  final double score;
}

/// Search in everyday words: tolerates misspellings and common synonyms
/// ("gpay" finds UPI content, "hackd" finds hacked-account help).
class SearchService {
  const SearchService();

  List<SearchResult> search(
    String query,
    List<ContentItem> items, {
    List<Topic> topicList = topics,
    String language = 'en',
    int limit = 30,
  }) {
    final terms = tokenize(query);
    if (terms.isEmpty) return const [];
    final expanded = [for (final t in terms) (t, expandToken(t))];
    final phrase = normalizeText(query);

    final results = <SearchResult>[];

    for (final item in items) {
      final t = item.textFor(language);
      final en = item.textFor('en');
      final fields = <(List<String>, double)>[
        (tokenize('${t.title} ${en.title}'), 3.0),
        (item.keywords.expand(tokenize).toList(), 2.5),
        (tokenize(topicById(item.categoryId)?.name ?? ''), 1.5),
        (tokenize('${t.summary} ${en.summary}'), 1.0),
      ];
      var score = _score(expanded, fields);
      if (score <= 0) continue;
      if (phrase.length > 3 &&
          (normalizeText(t.title).contains(phrase) || item.keywords.any((k) => normalizeText(k) == phrase))) {
        score += 3;
      }
      results.add(SearchResult.item(item, score));
    }

    for (final topic in topicList) {
      final score = _score(expanded, [
        (tokenize(topic.name), 3.0),
        (tokenize(topic.description), 1.0),
      ]);
      if (score > 0) results.add(SearchResult.topic(topic, score + 0.5));
    }

    results.sort((a, b) => b.score.compareTo(a.score));
    return results.take(limit).toList();
  }

  double _score(List<(String, Set<String>)> terms, List<(List<String>, double)> fields) {
    var total = 0.0;
    for (final (original, alternatives) in terms) {
      var best = 0.0;
      for (final (words, weight) in fields) {
        for (final w in words) {
          if (tokenMatches(original, w)) {
            if (weight > best) best = weight;
          } else if (alternatives.any((alt) => alt != original && tokenMatches(alt, w))) {
            if (weight * 0.6 > best) best = weight * 0.6;
          }
        }
      }
      total += best;
    }
    return total;
  }
}
