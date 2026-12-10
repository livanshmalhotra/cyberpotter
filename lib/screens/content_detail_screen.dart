import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../data/topics.dart';
import '../models/content.dart';
import '../models/enums.dart';
import '../navigation.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

/// Detail view for alerts, tips, articles and action guides.
///
/// Explain → example → action: every screen ends with clear next steps.
class ContentDetailScreen extends StatelessWidget {
  const ContentDetailScreen({super.key, required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = context.watch<ContentRepository>();
    final item = repo.byId(itemId);

    // Withdrawn or retargeted content disappears cleanly, even if the screen
    // was already open when an admin changed it.
    if (item == null || !repo.isVisibleTo(item, state.viewer)) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: EmptyState(
            icon: Icons.inbox_outlined,
            title: "This isn't available any more",
            message: 'It may have been updated or withdrawn. The latest alerts are always on the Home screen.',
            actions: [
              FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Go back')),
            ],
          ),
        ),
      );
    }

    final lang = state.language;
    final t = item.textFor(lang);
    final missingTranslation = lang != 'en' && !item.hasLanguage(lang);
    final locked = item.requiresLogin && !state.isSignedIn;
    final topic = topicById(item.categoryId);
    final cp = context.cp;

    return Scaffold(
      appBar: AppBar(
        title: Text(item.type.label),
        actions: [
          IconButton(
            tooltip: 'Share with family',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => _share(context, t),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x4),
        children: [
          if (missingTranslation) ...[
            InfoBanner(
              'Not yet available in ${AppLanguage.fromCode(lang).nativeName}. Showing English.',
              icon: Icons.translate_rounded,
            ),
            const SizedBox(height: CpSpace.l),
          ],
          if (item.type == ContentType.guide && item.severity == Severity.urgent) ...[
            const EmergencyCallCard(
              title: 'Money involved? Call 1930 first',
              message:
                  'The National Cyber Crime Helpline can try to freeze the money. The sooner you call, the better.',
            ),
            const SizedBox(height: CpSpace.l),
          ],
          Wrap(spacing: 6, runSpacing: 6, children: [
            Pill(item.type.label, icon: iconForType(item.type)),
            if (item.type == ContentType.alert || item.type == ContentType.guide) SeverityPill(item.severity),
            if (topic != null) Pill(topic.name),
          ]),
          const SizedBox(height: CpSpace.m),
          Semantics(header: true, child: Text(t.title, style: context.text.headlineMedium)),
          const SizedBox(height: CpSpace.s),
          Text(t.summary, style: context.text.bodyLarge),
          const SizedBox(height: CpSpace.s),
          Text(
            'Updated ${timeAgo(item.updatedAt)} · Reviewed by Cyber Potter\'s expert team',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: CpSpace.xl),
          if (locked)
            _LoginWall(onSignIn: () => Nav.openSignIn(context))
          else
            for (final (i, s) in t.sections.indexed) ...[
              if (i > 0) const SizedBox(height: CpSpace.m),
              _SectionView(s),
            ],
          const SizedBox(height: CpSpace.xxl),
          ..._actions(context, item, t),
          const SizedBox(height: CpSpace.s),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () => _share(context, t),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Share with family'),
            ),
          ),
          if (item.type == ContentType.alert || item.type == ContentType.guide) ...[
            const SizedBox(height: CpSpace.l),
            Text(
              "Cyber Potter is an awareness initiative, not a government or police service. We don't take reports, but we'll point you to the official ones.",
              style: context.text.bodySmall?.copyWith(color: cp.muted),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _actions(BuildContext context, ContentItem item, ItemText t) {
    Widget full(Widget b) => Padding(
          padding: const EdgeInsets.only(bottom: CpSpace.s),
          child: SizedBox(width: double.infinity, child: b),
        );

    switch (item.type) {
      case ContentType.alert:
        return [
          full(FilledButton(
            onPressed: () =>
                item.relatedId != null ? Nav.openById(context, item.relatedId!) : Nav.openWhatHappened(context),
            child: const Text('I think this happened to me'),
          )),
          full(OutlinedButton.icon(
            onPressed: () => Nav.openChat(context, query: item.keywords.isNotEmpty ? item.keywords.first : t.title),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Ask the chatbot'),
          )),
          full(OutlinedButton.icon(
            onPressed: () => Nav.openReport(context),
            icon: const Icon(Icons.flag_outlined),
            label: const Text('Report officially'),
          )),
        ];
      case ContentType.guide:
        return [
          full(FilledButton.icon(
            onPressed: () => Nav.openReport(context, kind: _reportKindFor(item.id)),
            icon: const Icon(Icons.flag_outlined),
            label: const Text('Prepare to report officially'),
          )),
          full(OutlinedButton.icon(
            onPressed: () => Nav.openExpert(context),
            icon: const Icon(Icons.support_agent),
            label: const Text('Ask an expert'),
          )),
          full(OutlinedButton.icon(
            onPressed: () => Nav.openChat(context),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Ask the chatbot'),
          )),
        ];
      case ContentType.tip:
      case ContentType.short:
        final topic = topicById(item.categoryId);
        return [
          if (topic != null)
            full(OutlinedButton(
              onPressed: () => Nav.openTopic(context, topic.id),
              child: Text('Learn more about ${topic.name.toLowerCase()}'),
            )),
        ];
      case ContentType.article:
        return [
          full(OutlinedButton(
            onPressed: () => Nav.openWhatHappened(context),
            child: const Text('Something happened? Get help'),
          )),
        ];
    }
  }

  static String? _reportKindFor(String guideId) => switch (guideId) {
        'g_money' || 'g_otp' => 'money',
        'g_bullying' || 'g_threat' || 'g_deepfake' || 'g_fake_profile' => 'harassment',
        'g_hacked' => 'hacked',
        'g_suspicious' || 'g_link' => 'fraudCall',
        _ => null,
      };

  void _share(BuildContext context, ItemText t) {
    final actionSection = t.sections.where((s) => s.tone == SectionTone.action).firstOrNull;
    final buffer = StringBuffer()
      ..writeln(t.title)
      ..writeln()
      ..writeln(t.summary);
    if (actionSection != null && actionSection.bullets.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('${actionSection.heading}:');
      for (final b in actionSection.bullets) {
        buffer.writeln('• $b');
      }
    }
    buffer
      ..writeln()
      ..writeln('Money lost to fraud? Call 1930. Report cybercrime at cybercrime.gov.in')
      ..writeln('Shared from Cyber Potter');
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied. Paste it into WhatsApp or SMS to share with family.')),
    );
  }
}

class _SectionView extends StatelessWidget {
  const _SectionView(this.section);
  final ContentSection section;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final (bg, fg, icon) = switch (section.tone) {
      SectionTone.caution => (cp.warmSoft, cp.warm, Icons.warning_amber_rounded),
      SectionTone.action => (cp.sparkSoft, cp.sparkText, Icons.task_alt_rounded),
      SectionTone.normal => (cp.paper, cp.navy, Icons.info_outline),
    };
    final numbered = section.tone == SectionTone.action;

    return CpCard(
      color: bg,
      borderColor: section.tone == SectionTone.normal ? null : Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 22, color: fg),
            const SizedBox(width: CpSpace.s),
            Expanded(child: Semantics(header: true, child: Text(section.heading, style: context.text.titleLarge))),
          ]),
          if (section.body != null) ...[
            const SizedBox(height: CpSpace.s),
            Text(section.body!, style: context.text.bodyLarge),
          ],
          if (section.bullets.isNotEmpty) const SizedBox(height: CpSpace.s),
          for (final (i, b) in section.bullets.indexed)
            Padding(
              padding: const EdgeInsets.only(top: CpSpace.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(
                      numbered ? '${i + 1}.' : '•',
                      style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w700, color: fg),
                    ),
                  ),
                  Expanded(child: Text(b, style: context.text.bodyLarge)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LoginWall extends StatelessWidget {
  const _LoginWall({required this.onSignIn});
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return CpCard(
      color: cp.sparkSoft,
      borderColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(Icons.lock_outline, background: cp.paper, foreground: cp.sparkText),
          const SizedBox(height: CpSpace.m),
          Text('Sign in to read the full guide', style: context.text.titleLarge),
          const SizedBox(height: CpSpace.s),
          Text(
            'Deep dives are for registered users. Alerts, tips and "What do I do now?" guides stay free for everyone.',
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: CpSpace.l),
          SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: onSignIn, child: const Text('Sign in with mobile number'))),
        ],
      ),
    );
  }
}
