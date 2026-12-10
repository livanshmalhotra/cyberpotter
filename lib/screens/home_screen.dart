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
import 'shell.dart';

/// Quick entry points into the action guides.
const _helpOptions = <(String, String)>[
  ('I got a suspicious message', 'g_suspicious'),
  ('My account was hacked', 'g_hacked'),
  ("I'm being bullied", 'g_bullying'),
  ('I shared my OTP or details', 'g_otp'),
  ('I lost money', 'g_money'),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = context.watch<ContentRepository>();
    final viewer = state.viewer;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;

    final alerts = repo.visible(viewer, type: ContentType.alert);
    final tips = repo.visible(viewer, type: ContentType.tip);
    final shorts = repo.visible(viewer, type: ContentType.short);
    final articles = repo.visible(viewer, type: ContentType.article);
    final forYou = state.isSignedIn ? repo.forYou(viewer) : const <ContentItem>[];
    final top = alerts.isEmpty ? null : alerts.first;
    final senior = state.seniorMode;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(CpSpace.gutter, CpSpace.m, CpSpace.gutter, CpSpace.x3),
          children: [
            const _Header(),
            const SizedBox(height: CpSpace.l),
            const _SearchField(),
            if (!state.isSignedIn) ...[
              const SizedBox(height: CpSpace.l),
              const _GuestBanner(),
            ],
            if (top != null) ...[
              SectionHeader(
                senior ? 'Latest scam alert' : 'Scam alert',
                actionLabel: alerts.length > 1 ? 'See all' : null,
                onAction: () => Nav.openAlerts(context),
              ),
              UrgentAlertCard(top),
            ],
            const SectionHeader('What do you need help with?'),
            if (senior)
              CardList(children: [for (final (label, id) in _helpOptions) _HelpOption(label: label, guideId: id)])
            else
              TwoColumnWrap(children: [for (final (label, id) in _helpOptions) _HelpOption(label: label, guideId: id)]),
            if (senior) ...[
              const SizedBox(height: CpSpace.l),
              const EmergencyCallCard(),
              if (tips.isNotEmpty) ...[
                const SectionHeader('Safety tips'),
                CardList(children: [for (final t in tips.take(3)) ItemTile(t)]),
              ],
            ] else ...[
              if (tips.isNotEmpty) ...[
                const SectionHeader('Quick cyber tips', subtitle: 'One idea, one minute'),
                _HorizontalList(
                  height: 206 * scale,
                  children: [for (final t in tips) TipCard(t)],
                ),
              ],
              if (shorts.isNotEmpty) ...[
                const SectionHeader('Cyber Shorts', subtitle: 'Learn in under a minute'),
                _HorizontalList(
                  height: 210 * scale,
                  children: [for (final s in shorts) ShortCard(s, height: 210 * scale)],
                ),
              ],
              SectionHeader(
                'Explore topics',
                actionLabel: 'All topics',
                onAction: () => AppShell.of(context)?.goTo(1),
              ),
              TwoColumnWrap(children: [for (final t in topics.take(6)) TopicTile(t)]),
              if (forYou.isNotEmpty) ...[
                SectionHeader('For you', subtitle: _forYouSubtitle(state)),
                CardList(children: [for (final i in forYou.take(4)) ItemTile(i, badge: 'For you')]),
              ],
              if (articles.isNotEmpty) ...[
                const SectionHeader('Learn something new'),
                CardList(children: [for (final a in articles.take(3)) ItemTile(a)]),
              ],
            ],
            const SizedBox(height: CpSpace.x3),
            Center(
              child: Text(
                'Student-led · Expert-backed',
                style: context.text.labelSmall?.copyWith(color: context.cp.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _forYouSubtitle(AppState s) {
    final parts = [
      if (s.userType != null) s.userType!.label,
      if (s.ageBand != null) 'age ${s.ageBand!.label}',
    ];
    return parts.isEmpty ? 'Picked for you' : 'Picked for ${parts.join(', ')}';
  }
}

class _Header extends StatelessWidget {
  const _Header();

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cp = context.cp;
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Open profile',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Nav.openProfile(context),
            child: AvatarCircle(emoji: state.avatar, colorIndex: state.avatarColor, size: 48),
          ),
        ),
        const SizedBox(width: CpSpace.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.isSignedIn ? 'Welcome back' : 'Browsing as guest',
                style: context.text.bodySmall,
              ),
              Text(
                state.isSignedIn && state.firstName != null ? '${_greeting()}, ${state.firstName}' : _greeting(),
                style: context.text.headlineSmall,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Scam alerts',
          onPressed: () => Nav.openAlerts(context),
          icon: Icon(Icons.notifications_none_rounded, color: cp.navy),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Semantics(
      button: true,
      label: 'Search',
      child: CpCard(
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: 14),
        onTap: () => Nav.openSearch(context),
        child: Row(
          children: [
            Icon(Icons.search, color: cp.muted),
            const SizedBox(width: CpSpace.m),
            Expanded(
              child: Text(
                'Search: "shared OTP", "fake job"…',
                style: context.text.bodyMedium?.copyWith(color: cp.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestBanner extends StatelessWidget {
  const _GuestBanner();

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return CpCard(
      color: cp.sparkSoft,
      borderColor: Colors.transparent,
      onTap: () => Nav.openSignIn(context),
      child: Row(
        children: [
          IconBubble(Icons.person_add_alt_outlined, size: 40, background: cp.paper, foreground: cp.sparkText),
          const SizedBox(width: CpSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sign in for alerts made for you', style: context.text.titleSmall?.copyWith(color: cp.navy)),
                const SizedBox(height: 2),
                Text('Your name and mobile number. No email.', style: context.text.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: cp.navy),
        ],
      ),
    );
  }
}

class _HelpOption extends StatelessWidget {
  const _HelpOption({required this.label, required this.guideId});
  final String label;
  final String guideId;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final urgent = guideId == 'g_money' || guideId == 'g_otp';
    return CpCard(
      padding: const EdgeInsets.all(CpSpace.m),
      onTap: () => Nav.openById(context, guideId),
      child: Row(
        children: [
          IconBubble(
            guideIcons[guideId] ?? Icons.help_outline,
            size: 36,
            background: urgent ? cp.warmSoft : cp.blueSoft,
            foreground: urgent ? cp.warm : cp.navy,
          ),
          const SizedBox(width: CpSpace.s + 2),
          Expanded(child: Text(label, style: context.text.labelLarge?.copyWith(color: cp.navy))),
        ],
      ),
    );
  }
}

class _HorizontalList extends StatelessWidget {
  const _HorizontalList({required this.height, required this.children});
  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: children.length,
        separatorBuilder: (_, __) => const SizedBox(width: CpSpace.m),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}
