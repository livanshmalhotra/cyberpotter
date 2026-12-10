import 'package:cyber_potter/data/content_repository.dart';
import 'package:cyber_potter/data/seed_content.dart';
import 'package:cyber_potter/data/topics.dart';
import 'package:cyber_potter/models/content.dart';
import 'package:cyber_potter/models/enums.dart';
import 'package:cyber_potter/services/chatbot_service.dart';
import 'package:cyber_potter/services/search_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 1, 10);
  late LocalContentRepository repo;

  setUp(() => repo = LocalContentRepository(buildSeedContent(now), scheduleCheck: const Duration(hours: 1)));
  tearDown(() => repo.dispose());

  group('seed content', () {
    test('ids are unique and every item has English text and a known topic', () {
      final ids = repo.allItems.map((i) => i.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final i in repo.allItems) {
        expect(i.hasLanguage('en'), isTrue, reason: i.id);
        expect(topicById(i.categoryId), isNotNull, reason: i.id);
        expect(i.audience.isValid, isTrue, reason: i.id);
        if (i.relatedId != null) expect(repo.byId(i.relatedId!), isNotNull, reason: i.id);
      }
    });

    test('every guide id used by the app exists', () {
      for (final id in guideIcons.keys) {
        expect(repo.byId(id)?.type, ContentType.guide, reason: id);
      }
    });

    test('language falls back to English', () {
      final item = repo.byId('a_task_job')!;
      expect(item.hasLanguage('ta'), isFalse);
      expect(item.textFor('ta').title, item.textFor('en').title);
      expect(repo.byId('a_kyc')!.textFor('hi').title, isNot(repo.byId('a_kyc')!.textFor('en').title));
    });
  });

  group('audience targeting', () {
    test('guests only see "All users" content', () {
      final items = repo.visible(const Viewer.guest(), now: now);
      expect(items, isNotEmpty);
      expect(items.every((i) => i.audience.allUsers), isTrue);
    });

    test('targeted content reaches only the matching audience', () {
      final student = repo.visible(const Viewer(userType: UserType.student, ageBand: AgeBand.a14to15), now: now);
      final senior = repo.visible(const Viewer(userType: UserType.senior, ageBand: AgeBand.a55plus), now: now);
      expect(student.any((i) => i.id == 'a_gaming_currency'), isTrue);
      expect(senior.any((i) => i.id == 'a_gaming_currency'), isFalse);
      expect(senior.any((i) => i.id == 't_callback'), isTrue);
      expect(student.any((i) => i.id == 't_callback'), isFalse);
    });

    test('an audience with nothing selected is never shown', () {
      expect(const Audience().matches(UserType.student, AgeBand.a14to15), isFalse);
    });

    test('drafts are hidden; scheduled items go live at their time; withdrawn disappear', () {
      final base = repo.byId('t_otp')!;
      repo.upsert(ContentItem(
        id: 'x',
        type: ContentType.tip,
        categoryId: 'banking',
        text: base.text,
        updatedAt: now,
        status: PublishStatus.scheduled,
        publishAt: now.add(const Duration(minutes: 5)),
      ));
      bool visibleAt(DateTime t) => repo.visible(const Viewer.guest(), now: t).any((i) => i.id == 'x');
      expect(visibleAt(now), isFalse);
      expect(visibleAt(now.add(const Duration(minutes: 6))), isTrue);

      repo.setStatus('x', PublishStatus.draft);
      expect(visibleAt(now.add(const Duration(minutes: 6))), isFalse);

      repo.setStatus('t_otp', PublishStatus.withdrawn);
      expect(repo.visible(const Viewer.guest(), now: now).any((i) => i.id == 't_otp'), isFalse);
    });

    test('alerts are ordered by severity', () {
      final alerts = repo.visible(const Viewer.guest(), type: ContentType.alert, now: now);
      for (var i = 1; i < alerts.length; i++) {
        expect(alerts[i - 1].severity.index >= alerts[i].severity.index, isTrue);
      }
    });
  });

  group('search', () {
    const search = SearchService();
    List<String> ids(String q) =>
        search.search(q, repo.visible(const Viewer.guest(), now: now)).map((r) => r.item?.id ?? r.topic!.id).toList();

    test('finds content from everyday words', () {
      expect(ids('shared my otp'), contains('g_otp'));
      expect(ids('digital arrest'), contains('a_digital_arrest'));
    });

    test('tolerates misspellings and synonyms', () {
      expect(ids('hackd acount'), contains('g_hacked'));
      expect(ids('gpay refund'), contains('a_upi_collect'));
      expect(ids('buliying'), contains('g_bullying'));
    });

    test('nonsense finds nothing', () {
      expect(ids('zzqx'), isEmpty);
    });
  });

  group('chatbot', () {
    final bot = ChatbotService();

    test('escalates money loss to 1930', () {
      final r = bot.respond('I lost money on a UPI fraud');
      expect(r.escalate, isTrue);
      expect(r.actions.any((a) => a.value == '1930'), isTrue);
    });

    test('crisis language always routes to human help', () {
      final r = bot.respond('my account got hacked and I want to end my life');
      expect(r.escalate, isTrue);
      expect(r.actions.any((a) => a.value == '14416'), isTrue);
    });

    test('never calls a link safe', () {
      final r = bot.respond('is this link safe?');
      expect(r.text.toLowerCase(), isNot(contains('is safe')));
      expect(r.actions.any((a) => a.value == 'g_link'), isTrue);
    });

    test('says so when it does not understand', () {
      final r = bot.respond('what is the weather tomorrow');
      expect(r.text, contains("not sure"));
    });

    test('every action points at real content', () {
      for (final q in [
        'otp',
        'hacked',
        'bullying',
        'fake profile',
        'deepfake',
        'link',
        'suspicious sms',
        'job',
        'upi',
        'password',
        'gaming',
        'digital arrest',
        'blackmail',
        'lost money',
      ]) {
        for (final a in bot.respond(q).actions) {
          if (a.kind == BotActionKind.openItem) expect(repo.byId(a.value!), isNotNull, reason: '$q → ${a.value}');
          if (a.kind == BotActionKind.topic) expect(topicById(a.value!), isNotNull, reason: '$q → ${a.value}');
        }
      }
    });
  });
}
