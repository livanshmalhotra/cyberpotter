import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/topics.dart';
import '../models/content.dart';
import '../navigation.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// The visually prominent alert card at the top of Home.
class UrgentAlertCard extends StatelessWidget {
  const UrgentAlertCard(this.item, {super.key});
  final ContentItem item;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final t = item.textFor(context.watch<AppState>().language);
    return CpCard(
      color: cp.warmSoft,
      borderColor: Colors.transparent,
      radius: CpRadius.feature,
      padding: const EdgeInsets.all(CpSpace.xl),
      onTap: () => Nav.openItem(context, item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            Pill('Scam alert', background: cp.paper, foreground: cp.warm, icon: Icons.campaign_outlined),
            SeverityPill(item.severity),
          ]),
          const SizedBox(height: CpSpace.m),
          Text(t.title, style: context.text.headlineSmall),
          const SizedBox(height: CpSpace.s),
          Text(t.summary, style: context.text.bodyMedium),
          const SizedBox(height: CpSpace.m),
          Row(children: [
            Text('Read what to do', style: context.text.labelLarge?.copyWith(color: cp.navy)),
            const SizedBox(width: 4),
            Icon(Icons.arrow_forward_rounded, size: 18, color: cp.navy),
          ]),
        ],
      ),
    );
  }
}

class AlertCard extends StatelessWidget {
  const AlertCard(this.item, {super.key});
  final ContentItem item;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final t = item.textFor(context.watch<AppState>().language);
    return CpCard(
      onTap: () => Nav.openItem(context, item),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(Icons.campaign_outlined, background: cp.warmSoft, foreground: cp.warm),
          const SizedBox(width: CpSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(spacing: 6, runSpacing: 4, children: [
                  SeverityPill(item.severity),
                  if (topicById(item.categoryId) case final topic?) Pill(topic.name),
                ]),
                const SizedBox(height: 6),
                Text(t.title, style: context.text.titleMedium?.copyWith(color: cp.navy)),
                const SizedBox(height: 2),
                Text(t.summary, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text('Updated ${timeAgo(item.updatedAt)}', style: context.text.labelSmall?.copyWith(color: cp.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TipCard extends StatelessWidget {
  const TipCard(this.item, {super.key, this.width = 260});
  final ContentItem item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final t = item.textFor(context.watch<AppState>().language);
    return SizedBox(
      width: width,
      child: CpCard(
        onTap: () => Nav.openItem(context, item),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBubble(Icons.lightbulb_outline, size: 36, background: cp.sparkSoft, foreground: cp.sparkText),
            const SizedBox(height: CpSpace.m),
            Text(t.title,
                style: context.text.titleMedium?.copyWith(color: cp.navy),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(t.summary, style: context.text.bodySmall, maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class ShortCard extends StatelessWidget {
  const ShortCard(this.item, {super.key, this.width = 150, this.height = 210});
  final ContentItem item;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final t = item.textFor(context.watch<AppState>().language);
    return Semantics(
      button: true,
      label: 'Cyber Short: ${t.title}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(CpRadius.card),
          onTap: () => Nav.openItem(context, item),
          child: Ink(
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(CpRadius.card),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [cp.navy, const Color(0xFF1C4A7A)],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(CpSpace.m + 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: cp.paper.withValues(alpha: 0.18), shape: BoxShape.circle),
                    child: Icon(Icons.play_arrow_rounded, color: cp.paper),
                  ),
                  const Spacer(),
                  Text(
                    t.title,
                    style: context.text.titleSmall?.copyWith(color: cp.paper, height: 1.3),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text('${item.readMinutes} min',
                      style: context.text.labelSmall?.copyWith(color: cp.paper.withValues(alpha: 0.75))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row for lists of any content type.
class ItemTile extends StatelessWidget {
  const ItemTile(this.item, {super.key, this.badge});
  final ContentItem item;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final state = context.watch<AppState>();
    final t = item.textFor(state.language);
    final locked = item.requiresLogin && !state.isSignedIn;
    final isGuide = item.type == ContentType.guide;
    final icon = isGuide ? (guideIcons[item.id] ?? Icons.fact_check_outlined) : iconForType(item.type);
    return CpCard(
      onTap: () => Nav.openItem(context, item),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(
            icon,
            background: item.type == ContentType.alert || (isGuide && item.severity == Severity.urgent)
                ? cp.warmSoft
                : cp.blueSoft,
            foreground:
                item.type == ContentType.alert || (isGuide && item.severity == Severity.urgent) ? cp.warm : cp.navy,
          ),
          const SizedBox(width: CpSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(spacing: 6, runSpacing: 4, children: [
                  Pill(item.type.label),
                  if (badge != null) Pill(badge!, background: cp.successSoft, foreground: cp.success),
                  if (locked)
                    Pill('Sign in to read',
                        icon: Icons.lock_outline, background: cp.sparkSoft, foreground: cp.sparkText),
                ]),
                const SizedBox(height: 6),
                Text(t.title, style: context.text.titleMedium?.copyWith(color: cp.navy)),
                const SizedBox(height: 2),
                Text(t.summary, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (item.type == ContentType.article) ...[
                  const SizedBox(height: 4),
                  Text('${item.readMinutes} min read', style: context.text.labelSmall?.copyWith(color: cp.muted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TopicTile extends StatelessWidget {
  const TopicTile(this.topic, {super.key});
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    return CpCard(
      padding: const EdgeInsets.all(CpSpace.m),
      onTap: () => Nav.openTopic(context, topic.id),
      child: Row(
        children: [
          IconBubble(topic.icon, size: 36),
          const SizedBox(width: CpSpace.s + 2),
          Expanded(child: Text(topic.name, style: context.text.labelLarge?.copyWith(color: context.cp.navy))),
        ],
      ),
    );
  }
}

/// Two-column grid that grows with large text instead of overflowing.
class TwoColumnWrap extends StatelessWidget {
  const TwoColumnWrap({super.key, required this.children, this.spacing = CpSpace.s + 2});
  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth > 560 ? 3 : 2;
      final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [for (final c in children) SizedBox(width: width, child: c)],
      );
    });
  }
}

/// Spaces a list of cards vertically.
class CardList extends StatelessWidget {
  const CardList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: CpSpace.s + 2),
          children[i],
        ],
      ],
    );
  }
}
