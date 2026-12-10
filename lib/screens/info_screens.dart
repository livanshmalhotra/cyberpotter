import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../data/topics.dart';
import '../models/content.dart';
import '../navigation.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/content_cards.dart';

/// The Information tab: knowledge hub, categories, guides and articles.
class InfoScreen extends StatelessWidget {
  const InfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = context.watch<ContentRepository>();
    final v = state.viewer;
    final alerts = repo.visible(v, type: ContentType.alert);
    final guides = repo.visible(v, type: ContentType.guide);
    final articles = repo.visible(v, type: ContentType.article);
    final shorts = repo.visible(v, type: ContentType.short);

    return Scaffold(
      appBar: AppBar(title: const Text('Information')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          Text(
            'Everything you need to understand online risks, in plain words.',
            style: context.text.bodyMedium?.copyWith(color: context.cp.muted),
          ),
          const SizedBox(height: CpSpace.l),
          CpCard(
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: 14),
            onTap: () => Nav.openSearch(context),
            child: Row(children: [
              Icon(Icons.search, color: context.cp.muted),
              const SizedBox(width: CpSpace.m),
              Text('Search information', style: context.text.bodyMedium?.copyWith(color: context.cp.muted)),
            ]),
          ),
          const SectionHeader('Explore topics'),
          TwoColumnWrap(children: [for (final t in topics) TopicTile(t)]),
          if (alerts.isNotEmpty) ...[
            SectionHeader('Latest scam alerts', actionLabel: 'See all', onAction: () => Nav.openAlerts(context)),
            CardList(children: [for (final a in alerts.take(3)) AlertCard(a)]),
          ],
          SectionHeader(
            'If something went wrong',
            subtitle: 'Step-by-step action guides',
            actionLabel: 'See all',
            onAction: () => Nav.openWhatHappened(context),
          ),
          CardList(children: [for (final g in guides.take(4)) ItemTile(g)]),
          if (articles.isNotEmpty) ...[
            const SectionHeader('Deep dives', subtitle: 'Longer reads, reviewed by experts'),
            CardList(children: [for (final a in articles) ItemTile(a)]),
          ],
          if (shorts.isNotEmpty) ...[
            const SectionHeader('Cyber Shorts'),
            CardList(children: [for (final s in shorts) ItemTile(s)]),
          ],
        ],
      ),
    );
  }
}

class TopicScreen extends StatelessWidget {
  const TopicScreen({super.key, required this.topicId});
  final String topicId;

  @override
  Widget build(BuildContext context) {
    final topic = topicById(topicId);
    final state = context.watch<AppState>();
    final repo = context.watch<ContentRepository>();
    final items = repo.visible(state.viewer, categoryId: topicId);
    final cp = context.cp;

    if (topic == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.explore_off_outlined,
          title: "We couldn't find that topic",
          message: 'Try the Information tab to browse all topics.',
        ),
      );
    }

    final groups = <ContentType, List<ContentItem>>{};
    for (final i in items) {
      groups.putIfAbsent(i.type, () => []).add(i);
    }
    const order = [ContentType.alert, ContentType.guide, ContentType.tip, ContentType.short, ContentType.article];

    return Scaffold(
      appBar: AppBar(title: Text(topic.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          CpCard(
            color: cp.blueSoft,
            borderColor: Colors.transparent,
            child: Row(children: [
              IconBubble(topic.icon, size: 52, background: cp.paper),
              const SizedBox(width: CpSpace.l),
              Expanded(child: Text(topic.description, style: context.text.bodyLarge)),
            ]),
          ),
          if (items.isEmpty)
            EmptyState(
              icon: Icons.inbox_outlined,
              title: 'More coming soon',
              message: "We're adding more on this topic. Meanwhile, the chatbot can help.",
              actions: [
                OutlinedButton(
                    onPressed: () => Nav.openChat(context, query: topic.name), child: const Text('Ask the chatbot')),
              ],
            )
          else
            for (final type in order)
              if (groups[type] case final list?) ...[
                SectionHeader(_groupTitle(type)),
                CardList(children: [for (final i in list) type == ContentType.alert ? AlertCard(i) : ItemTile(i)]),
              ],
          const SizedBox(height: CpSpace.xxl),
          CpCard(
            onTap: () => Nav.openWhatHappened(context),
            child: Row(children: [
              IconBubble(Icons.support_agent, background: cp.warmSoft, foreground: cp.warm),
              const SizedBox(width: CpSpace.m),
              Expanded(
                child:
                    Text('Something happened? Get help now', style: context.text.titleSmall?.copyWith(color: cp.navy)),
              ),
              Icon(Icons.chevron_right_rounded, color: cp.navy),
            ]),
          ),
        ],
      ),
    );
  }

  static String _groupTitle(ContentType t) => switch (t) {
        ContentType.alert => 'Scam alerts',
        ContentType.guide => 'What to do',
        ContentType.tip => 'Quick tips',
        ContentType.short => 'Cyber Shorts',
        ContentType.article => 'Deep dives',
      };
}

class AlertsListScreen extends StatefulWidget {
  const AlertsListScreen({super.key});

  @override
  State<AlertsListScreen> createState() => _AlertsListScreenState();
}

class _AlertsListScreenState extends State<AlertsListScreen> {
  Severity? _filter;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = context.watch<ContentRepository>();
    final all = repo.visible(state.viewer, type: ContentType.alert);
    final alerts = _filter == null ? all : all.where((a) => a.severity == _filter).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Scam alerts')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          Text(
            'New and common scams, explained simply. Checked by Cyber Potter\'s expert team.',
            style: context.text.bodyMedium?.copyWith(color: context.cp.muted),
          ),
          const SizedBox(height: CpSpace.l),
          Wrap(spacing: CpSpace.s, runSpacing: CpSpace.s, children: [
            SelectPill(label: 'All', selected: _filter == null, onTap: () => setState(() => _filter = null)),
            SelectPill(
                label: 'Urgent',
                selected: _filter == Severity.urgent,
                onTap: () => setState(() => _filter = Severity.urgent)),
            SelectPill(
              label: 'Important',
              selected: _filter == Severity.important,
              onTap: () => setState(() => _filter = Severity.important),
            ),
          ]),
          const SizedBox(height: CpSpace.l),
          if (alerts.isEmpty)
            const EmptyState(
              icon: Icons.notifications_off_outlined,
              title: 'No alerts here right now',
              message: "That's good news. We'll show new scams here as soon as our team checks them.",
            )
          else
            CardList(children: [for (final a in alerts) AlertCard(a)]),
        ],
      ),
    );
  }
}
