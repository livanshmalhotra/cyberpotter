import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../data/helplines.dart';
import '../models/content.dart';
import '../navigation.dart';
import '../services/launcher.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/content_cards.dart';

/// The Call / Help tab.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cp = context.cp;

    return Scaffold(
      appBar: AppBar(title: const Text('Call / Help')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          Text(
            "Something feels wrong? You're in the right place. Take a breath. We'll go step by step.",
            style: context.text.bodyLarge,
          ),
          const SizedBox(height: CpSpace.l),
          const EmergencyCallCard(),
          const SizedBox(height: CpSpace.s + 2),
          CpCard(
            onTap: () => Nav.openWhatHappened(context),
            color: cp.navy,
            borderColor: Colors.transparent,
            padding: const EdgeInsets.all(CpSpace.xl),
            child: Row(children: [
              IconBubble(Icons.fact_check_outlined, background: cp.paper.withValues(alpha: 0.15), foreground: cp.paper),
              const SizedBox(width: CpSpace.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('What do I do now?', style: context.text.titleLarge?.copyWith(color: cp.paper)),
                  const SizedBox(height: 2),
                  Text(
                    'Pick what happened and get clear, immediate steps.',
                    style: context.text.bodyMedium?.copyWith(color: cp.paper.withValues(alpha: 0.85)),
                  ),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: cp.paper),
            ]),
          ),
          const SectionHeader('More ways to get help'),
          CardList(children: [
            _HelpTile(
              icon: Icons.chat_bubble_outline,
              title: 'Ask the chatbot',
              subtitle: 'Describe it in your own words. Verified guidance only.',
              onTap: () => Nav.openChat(context),
            ),
            _HelpTile(
              icon: Icons.flag_outlined,
              title: 'How to report cybercrime',
              subtitle: 'Prepare your evidence and find the right official channel.',
              onTap: () => Nav.openReport(context),
            ),
            _HelpTile(
              icon: Icons.support_agent,
              title: 'Ask an expert',
              subtitle: state.isSignedIn
                  ? 'Send a question to a cyber-safety professional.'
                  : 'Sign in to send a question to a cyber-safety professional.',
              locked: !state.isSignedIn,
              onTap: () => Nav.openExpert(context),
            ),
            if (state.isSignedIn)
              _HelpTile(
                icon: Icons.inbox_outlined,
                title: 'My expert requests',
                subtitle: state.requests.isEmpty
                    ? 'Nothing sent yet'
                    : '${state.requests.length} request${state.requests.length == 1 ? '' : 's'}',
                onTap: () => Nav.openMyRequests(context),
              ),
          ]),
          const SectionHeader('Official helplines', subtitle: 'Free government and national services'),
          CardList(children: [for (final h in allHelplines) HelplineCard(h)]),
          const SizedBox(height: CpSpace.xl),
          const InfoBanner(
            "Cyber Potter is a student-led awareness initiative. We're not a government body or the police, and we don't take reports. We help you understand what happened and reach the right official service.",
            title: 'About our help',
          ),
        ],
      ),
    );
  }
}

class _HelpTile extends StatelessWidget {
  const _HelpTile(
      {required this.icon, required this.title, required this.subtitle, required this.onTap, this.locked = false});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return CpCard(
      onTap: onTap,
      child: Row(children: [
        IconBubble(icon),
        const SizedBox(width: CpSpace.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: context.text.titleMedium?.copyWith(color: cp.navy)),
            const SizedBox(height: 2),
            Text(subtitle, style: context.text.bodySmall),
          ]),
        ),
        Icon(locked ? Icons.lock_outline : Icons.chevron_right_rounded, color: cp.navy),
      ]),
    );
  }
}

/// "What happened?" — the entry point into the action guides.
class WhatHappenedScreen extends StatelessWidget {
  const WhatHappenedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final guides = context.watch<ContentRepository>().visible(state.viewer, type: ContentType.guide);

    return Scaffold(
      appBar: AppBar(title: const Text('What happened?')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          Text(
            "Pick the closest match. You'll get clear steps: what to do now, what to save, and where to report.",
            style: context.text.bodyLarge,
          ),
          const SizedBox(height: CpSpace.l),
          CardList(children: [for (final g in guides) ItemTile(g)]),
          const SizedBox(height: CpSpace.xl),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Nav.openChat(context),
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('Not sure? Describe it to the chatbot'),
            ),
          ),
          const SizedBox(height: CpSpace.s),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () => Launcher.call(context, emergency112.value),
              icon: const Icon(Icons.local_hospital_outlined),
              label: const Text('In danger right now? Call 112'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportKind {
  const _ReportKind(this.key, this.label, this.icon, this.channels, this.note);
  final String key;
  final String label;
  final IconData icon;
  final List<Helpline> channels;
  final String note;
}

const _reportKinds = [
  _ReportKind('money', 'Money was taken or I paid a scammer', Icons.currency_rupee, [helpline1930, cyberPortal],
      'Call 1930 as soon as you can. Quick reports give the best chance of stopping the money. Then file on the portal.'),
  _ReportKind(
      'harassment',
      'Bullying, harassment, threats or blackmail',
      Icons.mood_bad_outlined,
      [cyberPortal, women181, emergency112],
      'File a complaint on the portal. There is a section for crimes against women and children. If you are in danger, call 112.'),
  _ReportKind('child', 'A child is at risk', Icons.child_care_outlined, [childline1098, cyberPortal, emergency112],
      'Childline 1098 is free and open 24x7. Don\'t forward images of a child, even as evidence. Sharing them is a crime.'),
  _ReportKind('hacked', 'My account was hacked', Icons.lock_reset, [cyberPortal],
      "First recover the account using the app's official help page. If it's being used to cheat or threaten people, report it on the portal."),
  _ReportKind('fraudCall', 'A fraud call, SMS or WhatsApp (no money lost)', Icons.sms_failed_outlined, [chakshu],
      'Report suspected fraud communication on Sanchar Saathi (Chakshu). It helps block numbers used by scammers.'),
  _ReportKind('other', 'Something else', Icons.help_outline, [cyberPortal, helpline1930],
      'The National Cyber Crime Reporting Portal covers all types of cybercrime.'),
];

const _evidence = [
  'Screenshots of messages, chats or posts',
  'Phone numbers, usernames or profile links',
  'Website links (copy the full address)',
  'Transaction IDs (UTR), bank or UPI details',
  'Dates and times of what happened',
  'Emails, with the sender\'s full address',
];

/// Reporting guide: choose a category, prepare evidence, then go to the
/// official channel. Cyber Potter's role ends at guidance.
class ReportGuideScreen extends StatefulWidget {
  const ReportGuideScreen({super.key, this.initialKind});
  final String? initialKind;

  @override
  State<ReportGuideScreen> createState() => _ReportGuideScreenState();
}

class _ReportGuideScreenState extends State<ReportGuideScreen> {
  late String? _kind = widget.initialKind;
  final _checked = <int>{};

  @override
  Widget build(BuildContext context) {
    final kind = _reportKinds.where((k) => k.key == _kind).firstOrNull;
    final cp = context.cp;

    return Scaffold(
      appBar: AppBar(title: const Text('Report cybercrime')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          const InfoBanner(
            "Cyber Potter doesn't accept reports and isn't a government service. We'll help you get ready, then send you to the official channel.",
            title: 'Before you start',
            tone: BannerTone.caution,
          ),
          const SectionHeader('1. What happened?'),
          CardList(children: [
            for (final k in _reportKinds)
              OptionTile(
                label: k.label,
                selected: _kind == k.key,
                leading: IconBubble(k.icon, size: 36),
                onTap: () => setState(() => _kind = k.key),
              ),
          ]),
          const SectionHeader('2. Prepare your report',
              subtitle: 'Tick off what you have. This list stays on your phone.'),
          CpCard(
            padding: const EdgeInsets.symmetric(vertical: CpSpace.s, horizontal: CpSpace.xs),
            child: Column(children: [
              for (final (i, e) in _evidence.indexed)
                CheckboxListTile(
                  value: _checked.contains(i),
                  onChanged: (v) => setState(() {
                    if (v ?? false) {
                      _checked.add(i);
                    } else {
                      _checked.remove(i);
                    }
                  }),
                  title: Text(e, style: context.text.bodyMedium),
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: false,
                ),
            ]),
          ),
          const SizedBox(height: CpSpace.m),
          const InfoBanner(
            "Keep evidence on your phone. Don't send it to Cyber Potter. Don't delete chats, even if they upset you.",
            icon: Icons.folder_outlined,
          ),
          const SectionHeader('3. Where to report'),
          if (kind == null)
            Text('Choose what happened above to see the right place to report.',
                style: context.text.bodyMedium?.copyWith(color: cp.muted))
          else ...[
            Text(kind.note, style: context.text.bodyLarge),
            const SizedBox(height: CpSpace.m),
            CardList(children: [for (final h in kind.channels) HelplineCard(h)]),
          ],
          const SectionHeader('What to expect'),
          CpCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final line in const [
                "You'll get a complaint or acknowledgement number. Write it down and keep it safe.",
                'Use it to check progress on the portal or with the police.',
                'Never pay anyone who promises to speed up your case or recover money.',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('•  ', style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
                    Expanded(child: Text(line, style: context.text.bodyMedium)),
                  ]),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}
