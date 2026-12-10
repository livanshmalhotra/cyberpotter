import 'enums.dart';

enum ContentType {
  alert('Scam alert'),
  tip('Quick tip'),
  short('Cyber Short'),
  article('Article'),
  guide('Action guide');

  const ContentType(this.label);
  final String label;
}

enum Severity {
  info('Heads up'),
  important('Important'),
  urgent('Urgent');

  const Severity(this.label);
  final String label;
}

enum PublishStatus {
  draft('Draft'),
  scheduled('Scheduled'),
  published('Published'),
  withdrawn('Withdrawn');

  const PublishStatus(this.label);
  final String label;
}

/// Who an item is for. Every item must either be explicitly "All users" or
/// name at least one user type or age band. An empty, non-"all" audience is
/// treated as invalid and never shown, so content can't leak by accident.
class Audience {
  const Audience.all()
      : allUsers = true,
        userTypes = const {},
        ageBands = const {};

  const Audience({this.userTypes = const {}, this.ageBands = const {}}) : allUsers = false;

  final bool allUsers;
  final Set<UserType> userTypes;
  final Set<AgeBand> ageBands;

  bool get isValid => allUsers || userTypes.isNotEmpty || ageBands.isNotEmpty;

  /// Both filters must pass when both are set. Unknown viewer attributes
  /// (for example a guest) never match targeted content.
  bool matches(UserType? type, AgeBand? age) {
    if (allUsers) return true;
    if (!isValid) return false;
    if (userTypes.isNotEmpty && (type == null || !userTypes.contains(type))) return false;
    if (ageBands.isNotEmpty && (age == null || !ageBands.contains(age))) return false;
    return true;
  }

  factory Audience.fromJson(Map<String, dynamic> j) {
    if (j['all'] == true) return const Audience.all();
    return Audience(
      userTypes: _enumSet(UserType.values, j['userTypes']),
      ageBands: _enumSet(AgeBand.values, j['ageBands']),
    );
  }

  Map<String, dynamic> toJson() => {
        'all': allUsers,
        'userTypes': [for (final t in userTypes) t.name],
        'ageBands': [for (final a in ageBands) a.name],
      };

  String get label {
    if (allUsers) return 'All users';
    final parts = <String>[
      ...userTypes.map((t) => t.label),
      if (ageBands.isNotEmpty) 'Ages ${ageBands.map((a) => a.label).join(', ')}',
    ];
    return parts.isEmpty ? 'No audience' : parts.join(' · ');
  }
}

enum SectionTone { normal, caution, action }

class ContentSection {
  const ContentSection(this.heading, {this.body, this.bullets = const [], this.tone = SectionTone.normal});

  final String heading;
  final String? body;
  final List<String> bullets;
  final SectionTone tone;

  factory ContentSection.fromJson(Map<String, dynamic> j) => ContentSection(
        j['heading'] as String? ?? '',
        body: j['body'] as String?,
        bullets: _strings(j['bullets']),
        tone: _enumOr(SectionTone.values, j['tone'], SectionTone.normal),
      );

  Map<String, dynamic> toJson() => {
        'heading': heading,
        if (body != null) 'body': body,
        'bullets': bullets,
        'tone': tone.name,
      };
}

/// The text of an item in one language.
class ItemText {
  const ItemText({
    required this.title,
    required this.summary,
    this.sections = const [],
    this.frames = const [],
  });

  final String title;
  final String summary;
  final List<ContentSection> sections;

  /// Caption frames for Cyber Shorts.
  final List<String> frames;

  factory ItemText.fromJson(Map<String, dynamic> j) => ItemText(
        title: j['title'] as String? ?? '',
        summary: j['summary'] as String? ?? '',
        sections: [
          for (final s in (j['sections'] as List? ?? const []))
            if (s is Map) ContentSection.fromJson(Map<String, dynamic>.from(s)),
        ],
        frames: _strings(j['frames']),
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'summary': summary,
        'sections': [for (final s in sections) s.toJson()],
        'frames': frames,
      };
}

class ContentItem {
  const ContentItem({
    required this.id,
    required this.type,
    required this.categoryId,
    required this.text,
    required this.updatedAt,
    this.severity = Severity.info,
    this.audience = const Audience.all(),
    this.keywords = const [],
    this.requiresLogin = false,
    this.status = PublishStatus.published,
    this.publishAt,
    this.readMinutes = 2,
    this.relatedId,
  });

  final String id;
  final ContentType type;
  final String categoryId;

  /// Text keyed by language code. English ('en') is the fallback.
  final Map<String, ItemText> text;
  final DateTime updatedAt;
  final Severity severity;
  final Audience audience;
  final List<String> keywords;

  /// Deep-dive content is for registered users; basic safety stays free.
  final bool requiresLogin;
  final PublishStatus status;
  final DateTime? publishAt;
  final int readMinutes;

  /// For alerts: the action guide to open from "I think this happened to me".
  final String? relatedId;

  bool hasLanguage(String code) => text.containsKey(code);

  ItemText textFor(String code) => text[code] ?? text['en'] ?? text.values.first;

  /// Drafts and withdrawn items are never public. Scheduled items go live on
  /// their own at the set time.
  bool isLive(DateTime now) =>
      status == PublishStatus.published ||
      (status == PublishStatus.scheduled && publishAt != null && !publishAt!.isAfter(now));

  /// The shape the content API sends and the admin API takes.
  factory ContentItem.fromJson(Map<String, dynamic> j) {
    final text = <String, ItemText>{};
    final rawText = j['text'];
    if (rawText is Map) {
      for (final e in rawText.entries) {
        if (e.value is Map) text['${e.key}'] = ItemText.fromJson(Map<String, dynamic>.from(e.value as Map));
      }
    }
    return ContentItem(
      id: j['id'] as String,
      type: _enumOr(ContentType.values, j['type'], ContentType.tip),
      categoryId: j['categoryId'] as String? ?? '',
      text: text.isEmpty ? {'en': const ItemText(title: '', summary: '')} : text,
      updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      severity: _enumOr(Severity.values, j['severity'], Severity.info),
      audience: j['audience'] is Map
          ? Audience.fromJson(Map<String, dynamic>.from(j['audience'] as Map))
          : const Audience(),
      keywords: _strings(j['keywords']),
      requiresLogin: j['requiresLogin'] == true,
      status: _enumOr(PublishStatus.values, j['status'], PublishStatus.draft),
      publishAt: DateTime.tryParse(j['publishAt'] as String? ?? '')?.toLocal(),
      readMinutes: (j['readMinutes'] as num?)?.toInt() ?? 2,
      relatedId: j['relatedId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'categoryId': categoryId,
        'severity': severity.name,
        'audience': audience.toJson(),
        'keywords': keywords,
        'requiresLogin': requiresLogin,
        'status': status.name,
        'publishAt': publishAt?.toUtc().toIso8601String(),
        'readMinutes': readMinutes,
        'relatedId': relatedId,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'text': {for (final e in text.entries) e.key: e.value.toJson()},
      };

  ContentItem copyWith({PublishStatus? status, DateTime? publishAt, DateTime? updatedAt}) => ContentItem(
        id: id,
        type: type,
        categoryId: categoryId,
        text: text,
        updatedAt: updatedAt ?? this.updatedAt,
        severity: severity,
        audience: audience,
        keywords: keywords,
        requiresLogin: requiresLogin,
        status: status ?? this.status,
        publishAt: publishAt ?? this.publishAt,
        readMinutes: readMinutes,
        relatedId: relatedId,
      );
}

List<String> _strings(Object? v) => [for (final x in (v as List? ?? const [])) if (x is String) x];

T _enumOr<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

Set<T> _enumSet<T extends Enum>(List<T> values, Object? names) => {
      for (final n in (names as List? ?? const []))
        for (final v in values)
          if (v.name == n) v,
    };
