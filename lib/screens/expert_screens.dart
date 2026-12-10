import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expert_request.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

const _issueTypes = [
  'Online fraud or scam',
  'Cyberbullying or harassment',
  'Account security',
  'Privacy and personal data',
  "A child's safety",
  'Something else',
];

/// Ask an Expert (registered users only; guests see a login prompt first).
class ExpertRequestScreen extends StatefulWidget {
  const ExpertRequestScreen({super.key});

  @override
  State<ExpertRequestScreen> createState() => _ExpertRequestScreenState();
}

class _ExpertRequestScreenState extends State<ExpertRequestScreen> {
  // The controller lives as long as this screen, so typed text is kept if a
  // submit fails.
  final _description = TextEditingController();
  String? _issue;
  ContactMethod _contact = ContactMethod.inApp;
  bool _consent = false;
  bool _sending = false;
  String? _error;

  Future<void> _submit() async {
    if (_sending) return; // Duplicate-submit guard.
    final text = _description.text.trim();
    final problem = _issue == null
        ? 'Choose what your question is about.'
        : text.length < 20
            ? 'Tell us a little more (at least 20 characters) so the expert can help.'
            : !_consent
                ? 'Please tick the box to confirm you understand how Ask an Expert works.'
                : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    final state = context.read<AppState>();
    final navigator = Navigator.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // Stands in for the network call to the expert request queue.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      final request = state.addRequest(issueType: _issue!, description: text, contact: _contact);
      if (!mounted) return;
      navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => ExpertConfirmScreen(request: request)));
    } catch (_) {
      if (mounted) {
        setState(() => _error = "Something went wrong on our side. Your message is still here. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Scaffold(
      appBar: AppBar(title: const Text('Ask an expert')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          Text(
            'A cyber-safety professional working with Cyber Potter will read your question and reply.',
            style: context.text.bodyLarge,
          ),
          const SizedBox(height: CpSpace.l),
          const EmergencyCallCard(
            title: 'Lost money in the last few hours?',
            message: "Call 1930 first. Experts can't stop a payment; the helpline may be able to.",
          ),
          const SectionHeader('What is it about?'),
          Wrap(spacing: CpSpace.s, runSpacing: CpSpace.s, children: [
            for (final t in _issueTypes)
              SelectPill(label: t, selected: _issue == t, onTap: () => setState(() => _issue = t)),
          ]),
          const SectionHeader('What happened?'),
          TextField(
            controller: _description,
            minLines: 5,
            maxLines: 10,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: cpInput(context, hint: 'Describe what happened in your own words.'),
          ),
          const InfoBanner(
            "Never include passwords, OTPs, PINs or card numbers. Don't attach screenshots. Keep evidence on your phone.",
            tone: BannerTone.caution,
          ),
          const SectionHeader('How should we reply?'),
          for (final c in ContactMethod.values)
            Padding(
              padding: const EdgeInsets.only(bottom: CpSpace.s),
              child: OptionTile(label: c.label, selected: _contact == c, onTap: () => setState(() => _contact = c)),
            ),
          const SizedBox(height: CpSpace.l),
          CpCard(
            onTap: () => setState(() => _consent = !_consent),
            padding: const EdgeInsets.all(CpSpace.s),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Checkbox(value: _consent, onChanged: (v) => setState(() => _consent = v ?? false)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, right: CpSpace.s),
                  child: Text(
                    'I understand Cyber Potter gives guidance, not police action. Serious cases will be pointed to official channels.',
                    style: context.text.bodyMedium?.copyWith(color: cp.navy),
                  ),
                ),
              ),
            ]),
          ),
          if (_error != null) ...[
            const SizedBox(height: CpSpace.l),
            InfoBanner(_error!, tone: BannerTone.caution),
          ],
          const SizedBox(height: CpSpace.xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _sending ? null : _submit,
              child: _sending
                  ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: cp.paper))
                  : const Text('Send request'),
            ),
          ),
        ],
      ),
    );
  }
}

class ExpertConfirmScreen extends StatelessWidget {
  const ExpertConfirmScreen({super.key, required this.request});
  final ExpertRequest request;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(CpSpace.xxl),
          children: [
            IconBubble(Icons.check_rounded, size: 72, background: cp.successSoft, foreground: cp.success),
            const SizedBox(height: CpSpace.xl),
            Text("We've received your request", style: context.text.headlineMedium),
            const SizedBox(height: CpSpace.m),
            Text(
              'Reference ${request.ref}. An expert will reply ${request.contact == ContactMethod.inApp ? 'in the app' : 'by calling your registered number'}, usually within 2 working days.',
              style: context.text.bodyLarge,
            ),
            const SizedBox(height: CpSpace.l),
            const InfoBanner(
              'This is guidance, not police action. If money was lost or someone is in danger, use the official helplines in Call / Help.',
            ),
            const SizedBox(height: CpSpace.xxl),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(builder: (_) => const MyRequestsScreen()),
                ),
                child: const Text('View my requests'),
              ),
            ),
            const SizedBox(height: CpSpace.s),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Back to home'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MyRequestsScreen extends StatelessWidget {
  const MyRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final requests = context.watch<AppState>().requests;
    final cp = context.cp;
    return Scaffold(
      appBar: AppBar(title: const Text('My expert requests')),
      body: requests.isEmpty
          ? const Center(
              child: EmptyState(
                icon: Icons.inbox_outlined,
                title: 'No requests yet',
                message: 'When you ask an expert a question, you can follow it here.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
              itemCount: requests.length,
              separatorBuilder: (context, i) => const SizedBox(height: CpSpace.s + 2),
              itemBuilder: (context, i) {
                final r = requests[i];
                final d = r.createdAt;
                return CpCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(r.ref, style: context.text.titleMedium?.copyWith(color: cp.navy))),
                      Pill(r.status.label, background: cp.sparkSoft, foreground: cp.sparkText),
                    ]),
                    const SizedBox(height: 4),
                    Text('${r.issueType} · ${d.day}/${d.month}/${d.year}', style: context.text.bodySmall),
                    const SizedBox(height: CpSpace.s),
                    Text(r.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
                  ]),
                );
              },
            ),
    );
  }
}
