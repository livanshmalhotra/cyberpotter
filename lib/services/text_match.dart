import 'dart:math';

const _stopWords = {
  'the',
  'an',
  'is',
  'my',
  'me',
  'to',
  'of',
  'and',
  'or',
  'in',
  'on',
  'for',
  'it',
  'was',
  'what',
  'how',
  'do',
  'did',
  'does',
  'this',
  'that',
  'with',
  'am',
  'are',
  'be',
  'has',
  'have',
  'can',
  'should',
  'now',
  'someone',
  'some',
  'got',
  'get',
  'please',
  'from',
  'about',
  'at',
  'by',
  'so',
  'just',
  'i\'m',
  'im',
  'if',
  'there',
  'they',
  'them',
  'he',
  'she',
  'his',
  'her',
  'we',
  'you',
  'your',
  'a',
  'i',
};

/// Lowercases, strips punctuation and collapses spaces. Keeps Devanagari.
String normalizeText(String s) => s
    .toLowerCase()
    .replaceAll('’', "'")
    .replaceAll(RegExp(r"[^a-z0-9'ऀ-ॿ\s]"), ' ')
    .replaceAll("'", '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

List<String> tokenize(String s) =>
    normalizeText(s).split(' ').where((t) => t.length > 1 && !_stopWords.contains(t)).toList();

int levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  var curr = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    curr[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      curr[j] = min(min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
    }
    final tmp = prev;
    prev = curr;
    curr = tmp;
  }
  return prev[b.length];
}

/// Tolerates everyday misspellings: one typo for words of 4+ letters,
/// two for words of 7+.
bool fuzzyEquals(String a, String b) {
  if (a == b) return true;
  final shorter = min(a.length, b.length);
  if (shorter < 4) return false;
  final allowed = shorter >= 7 ? 2 : 1;
  if ((a.length - b.length).abs() > allowed) return false;
  return levenshtein(a, b) <= allowed;
}

/// True when a query word matches a word in the content: exact, a prefix
/// of 3+ letters ("hack" → "hacked"), or a near-miss spelling.
bool tokenMatches(String query, String target) =>
    query == target || (query.length >= 3 && target.startsWith(query)) || fuzzyEquals(query, target);

/// Groups of words people use for the same thing.
const synonymGroups = <List<String>>[
  ['otp', 'code', 'pin', 'verification'],
  ['hacked', 'hack', 'hacker', 'hacking', 'compromised', 'locked'],
  ['bullying', 'bully', 'bullied', 'harassment', 'harass', 'harassed', 'troll', 'trolling', 'abuse'],
  ['upi', 'gpay', 'phonepe', 'paytm', 'qr', 'payment'],
  ['money', 'fraud', 'paid', 'lost', 'debited', 'payment', 'scam'],
  ['job', 'jobs', 'internship', 'work', 'task', 'salary', 'hiring', 'recruiter'],
  ['link', 'links', 'phishing', 'url', 'website', 'clicked', 'click'],
  ['scam', 'scams', 'fraud', 'fake', 'cheat', 'cheated', 'dhokha'],
  ['police', 'arrest', 'cbi', 'customs', 'courier', 'parcel', 'impersonation'],
  ['deepfake', 'deepfakes', 'morphed', 'ai', 'clone', 'voice'],
  ['password', 'passwords', 'passphrase', 'login'],
  ['game', 'games', 'gaming', 'skins', 'diamonds', 'robux', 'bgmi'],
  ['blackmail', 'sextortion', 'threat', 'threats', 'threatening', 'extortion'],
  ['profile', 'account', 'impersonating', 'catfish'],
  ['child', 'children', 'kids', 'son', 'daughter', 'parent', 'parents'],
  ['loan', 'loans', 'lender', 'recovery'],
  ['message', 'sms', 'whatsapp', 'email', 'text'],
  ['privacy', 'private', 'footprint', 'location'],
];

/// The query word plus any words from its synonym groups.
Set<String> expandToken(String token) {
  final out = <String>{token};
  for (final group in synonymGroups) {
    if (group.any((w) => w == token || fuzzyEquals(w, token))) out.addAll(group);
  }
  return out;
}
