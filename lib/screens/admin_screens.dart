import 'package:flutter/material.dart';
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
import '../widgets/content_cards.dart' show TwoColumnWrap;
import 'profile_screens.dart' show showOptionSheet;

/// In-app demo of the content manager. It writes to the same repository the
/// app reads from, so publishing here shows up on Home straight away.
///
/// In production this lives in the separate web admin panel (PWA) with staff
/// login, 2-step verification, roles and an audit log, backed by the API.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  ContentType? _filter;

  void _actions(BuildContext context, ContentItem item) {
    final repo = context.read<ContentRepository>();
    final now = DateTime.now();
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CpSpace.l, 0, CpSpace.l, CpSpace.l),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CpSpace.s),
              child: Text(item.textFor('en').title, style: sheet.text.titleLarge),
            ),
            const SizedBox(height: CpSpace.s),
            if (!item.isLive(now))
              ListTile(
                leading: const Icon(Icons.publish_rounded),
                title: const Text('Publish now'),
                onTap: () {
                  repo.setStatus(item.id, PublishStatus.published);
                  Navigator.of(sheet).pop();
                },
              ),
            if (item.status != PublishStatus.draft)
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: const Text('Move to drafts'),
                onTap: () {
                  repo.setStatus(item.id, PublishStatus.draft);
                  Navigator.of(sheet).pop();
                },
              ),
            if (item.isLive(now))
              ListTile(
                leading: const Icon(Icons.unpublished_outlined),
                title: const Text('Withdraw from the app'),
                subtitle: const Text('It disappears for everyone, including open screens.'),
                onTap: () {
                  repo.setStatus(item.id, PublishStatus.withdrawn);
                  Navigator.of(sheet).pop();
                },
              ),
            if (item.isLive(now))
              ListTile(
                leading: const Icon(Icons.phone_android),
                title: const Text('View in the app'),
                onTap: () {
                  Navigator.of(sheet).pop();
                  Nav.openItem(context, item);
                },
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<ContentRepository>();
    final requests = context.watch<AppState>().requests;
    final cp = context.cp;
    final now = DateTime.now();
    final all = repo.allItems;
    final items = _filter == null ? all : all.where((i) => i.type == _filter).toList();

    int count(bool Function(ContentItem) test) => all.where(test).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Admin panel (demo)')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: cp.navy,
        foregroundColor: cp.paper,
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminEditorScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New content'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, 96),
        children: [
          const InfoBanner(
            'Demo only. In production, staff use the web admin panel with their own login, 2-step verification and an audit log. Changes here last until the app restarts.',
            title: 'Staff tools',
            tone: BannerTone.caution,
          ),
          const SizedBox(height: CpSpace.l),
          TwoColumnWrap(children: [
            _Stat('Live', count((i) => i.isLive(now))),
            _Stat('Scheduled', count((i) => i.status == PublishStatus.scheduled && !i.isLive(now))),
            _Stat('Drafts', count((i) => i.status == PublishStatus.draft)),
            _Stat('Withdrawn', count((i) => i.status == PublishStatus.withdrawn)),
            _Stat('Expert requests', requests.length),
            _Stat('Targeted items', count((i) => !i.audience.allUsers)),
          ]),
          if (requests.isNotEmpty) ...[
            const SectionHeader('Expert queue', subtitle: 'Newest first. Phone numbers stay masked.'),
            for (final r in requests)
              Padding(
                padding: const EdgeInsets.only(bottom: CpSpace.s),
                child: CpCard(
                  padding: const EdgeInsets.all(CpSpace.m + 2),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${r.ref} · ${r.issueType}', style: context.text.titleSmall?.copyWith(color: cp.navy)),
                        const SizedBox(height: 2),
                        Text(
                          [if (r.name != null) r.name!, r.contact.label].join(' · '),
                          style: context.text.bodySmall,
                        ),
                      ]),
                    ),
                    Pill(r.status.label),
                  ]),
                ),
              ),
          ],
          const SectionHeader('All content'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              SelectPill(label: 'All', selected: _filter == null, onTap: () => setState(() => _filter = null)),
              for (final t in ContentType.values) ...[
                const SizedBox(width: CpSpace.s),
                SelectPill(label: t.label, selected: _filter == t, onTap: () => setState(() => _filter = t)),
              ],
            ]),
          ),
          const SizedBox(height: CpSpace.m),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: CpSpace.s),
              child: CpCard(
                padding: const EdgeInsets.all(CpSpace.m + 2),
                onTap: () => _actions(context, item),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(item.textFor('en').title, style: context.text.titleSmall?.copyWith(color: cp.navy)),
                      const SizedBox(height: 2),
                      Text(
                        '${item.type.label} · ${item.audience.label} · ${item.text.keys.join(', ').toUpperCase()}',
                        style: context.text.bodySmall,
                      ),
                    ]),
                  ),
                  const SizedBox(width: CpSpace.s),
                  _StatusPill(item, now),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return CpCard(
      padding: const EdgeInsets.all(CpSpace.m + 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$value', style: context.text.headlineMedium),
        Text(label, style: context.text.bodySmall),
      ]),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.item, this.now);
  final ContentItem item;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    if (item.isLive(now)) return Pill('Live', background: cp.successSoft, foreground: cp.success);
    return switch (item.status) {
      PublishStatus.scheduled => Pill('Scheduled', background: cp.sparkSoft, foreground: cp.sparkText),
      PublishStatus.withdrawn => Pill('Withdrawn', background: cp.warmSoft, foreground: cp.warm),
      _ => const Pill('Draft'),
    };
  }
}

enum _Publish { draft, now, schedule }

class AdminEditorScreen extends StatefulWidget {
  const AdminEditorScreen({super.key});

  @override
  State<AdminEditorScreen> createState() => _AdminEditorScreenState();
}

class _AdminEditorScreenState extends State<AdminEditorScreen> {
  final _title = TextEditingController();
  final _summary = TextEditingController();
  final _body = TextEditingController();
  final _steps = TextEditingController();

  ContentType _type = ContentType.alert;
  Topic _topic = topics.first;
  String _lang = 'en';
  Severity _severity = Severity.important;
  bool _allUsers = true;
  final _userTypes = <UserType>{};
  final _ages = <AgeBand>{};
  _Publish _publish = _Publish.now;
  int _scheduleMinutes = 1;
  List<String> _errors = const [];

  static const _editableTypes = [ContentType.alert, ContentType.tip, ContentType.article];

  void _save() {
    final errors = <String>[
      if (_title.text.trim().isEmpty) 'Add a title.',
      if (_summary.text.trim().isEmpty) 'Add a short summary.',
      if (_body.text.trim().isEmpty) 'Add the main text.',
      if (!_allUsers && _userTypes.isEmpty && _ages.isEmpty)
        'Choose an audience, or switch on "All users". Content with no audience is never shown.',
    ];
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }

    final now = DateTime.now();
    final steps = _steps.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final isAlert = _type == ContentType.alert;
    final text = ItemText(
      title: _title.text.trim(),
      summary: _summary.text.trim(),
      sections: [
        ContentSection(isAlert ? "What's happening" : 'Details', body: _body.text.trim()),
        if (steps.isNotEmpty) ContentSection('What to do', bullets: steps, tone: SectionTone.action),
        if (isAlert)
          const ContentSection('Where to report',
              body: 'If you lost money, call 1930. Report cybercrime at cybercrime.gov.in.'),
      ],
    );

    final item = ContentItem(
      id: 'admin_${now.microsecondsSinceEpoch}',
      type: _type,
      categoryId: _topic.id,
      text: {_lang: text},
      updatedAt: now,
      severity: isAlert ? _severity : Severity.info,
      audience: _allUsers ? const Audience.all() : Audience(userTypes: {..._userTypes}, ageBands: {..._ages}),
      keywords: _title.text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.length > 3).toList(),
      requiresLogin: _type == ContentType.article,
      status: switch (_publish) {
        _Publish.draft => PublishStatus.draft,
        _Publish.now => PublishStatus.published,
        _Publish.schedule => PublishStatus.scheduled,
      },
      publishAt: _publish == _Publish.schedule ? now.add(Duration(minutes: _scheduleMinutes)) : null,
      relatedId: isAlert ? 'g_suspicious' : null,
    );

    context.read<ContentRepository>().upsert(item);
    final message = switch (_publish) {
      _Publish.draft => 'Saved as a draft. Drafts are never shown in the app.',
      _Publish.now => 'Published. It is live in the app now.',
      _Publish.schedule => 'Scheduled. It will go live in $_scheduleMinutes min.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _body.dispose();
    _steps.dispose();
    super.dispose();
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: CpSpace.xl, bottom: CpSpace.s),
        child: Text(text, style: context.text.titleSmall?.copyWith(color: context.cp.navy)),
      );

  Widget _pills<T>(List<T> values, bool Function(T) isSelected, String Function(T) label, void Function(T) onTap) =>
      Wrap(spacing: CpSpace.s, runSpacing: CpSpace.s, children: [
        for (final v in values)
          SelectPill(label: label(v), selected: isSelected(v), onTap: () => setState(() => onTap(v))),
      ]);

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Scaffold(
      appBar: AppBar(title: const Text('New content')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          _label('Type'),
          _pills<ContentType>(_editableTypes, (t) => t == _type, (t) => t.label, (t) => _type = t),
          _label('Topic'),
          CpCard(
            padding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: CpSpace.m),
            onTap: () async {
              final t = await showOptionSheet<Topic>(
                context,
                title: 'Topic',
                options: topics,
                label: (t) => t.name,
                selected: _topic,
              );
              if (t != null) setState(() => _topic = t);
            },
            child: Row(children: [
              Icon(_topic.icon, color: cp.navy),
              const SizedBox(width: CpSpace.m),
              Expanded(child: Text(_topic.name, style: context.text.bodyLarge)),
              Icon(Icons.expand_more_rounded, color: cp.navy),
            ]),
          ),
          _label('Language'),
          _pills<String>(
              const ['en', 'hi'], (l) => l == _lang, (l) => AppLanguage.fromCode(l).nativeName, (l) => _lang = l),
          _label('Title'),
          TextField(controller: _title, decoration: cpInput(context, hint: 'Fake electricity bill calls')),
          _label('Summary (one or two sentences)'),
          TextField(
              controller: _summary,
              maxLines: 2,
              decoration: cpInput(context, hint: 'What people will see on the card')),
          _label('Main text'),
          TextField(
              controller: _body,
              minLines: 3,
              maxLines: 8,
              decoration: cpInput(context, hint: 'Explain it simply. No jargon.')),
          _label('What to do (one step per line, optional)'),
          TextField(
              controller: _steps,
              minLines: 3,
              maxLines: 8,
              decoration: cpInput(context, hint: 'Hang up\nCall your bank on its official number')),
          if (_type == ContentType.alert) ...[
            _label('Severity'),
            _pills<Severity>(Severity.values, (s) => s == _severity, (s) => s.label, (s) => _severity = s),
          ],
          _label('Audience'),
          CpCard(
            padding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: CpSpace.s),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('All users', style: context.text.titleSmall?.copyWith(color: cp.navy)),
                  Text('Including guests', style: context.text.bodySmall),
                ]),
              ),
              Switch(value: _allUsers, onChanged: (v) => setState(() => _allUsers = v)),
            ]),
          ),
          if (!_allUsers) ...[
            const SizedBox(height: CpSpace.m),
            Text('User types (any of)', style: context.text.bodySmall),
            const SizedBox(height: CpSpace.s),
            _pills<UserType>(
              UserType.values,
              _userTypes.contains,
              (t) => t.label,
              (t) => _userTypes.contains(t) ? _userTypes.remove(t) : _userTypes.add(t),
            ),
            const SizedBox(height: CpSpace.m),
            Text('Age groups (any of)', style: context.text.bodySmall),
            const SizedBox(height: CpSpace.s),
            _pills<AgeBand>(
              AgeBand.values,
              _ages.contains,
              (a) => a.label,
              (a) => _ages.contains(a) ? _ages.remove(a) : _ages.add(a),
            ),
            const SizedBox(height: CpSpace.s),
            Text('Targeted content is never shown to guests.', style: context.text.bodySmall),
          ],
          _label('Publishing'),
          _pills<_Publish>(
            _Publish.values,
            (p) => p == _publish,
            (p) => switch (p) {
              _Publish.draft => 'Save as draft',
              _Publish.now => 'Publish now',
              _Publish.schedule => 'Schedule',
            },
            (p) => _publish = p,
          ),
          if (_publish == _Publish.schedule) ...[
            const SizedBox(height: CpSpace.m),
            _pills<int>(
                const [1, 5, 30], (m) => m == _scheduleMinutes, (m) => 'In $m min', (m) => _scheduleMinutes = m),
          ],
          if (_errors.isNotEmpty) ...[
            const SizedBox(height: CpSpace.xl),
            InfoBanner(_errors.join('\n'), title: 'Before saving', tone: BannerTone.caution),
          ],
          const SizedBox(height: CpSpace.xl),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _save, child: const Text('Save'))),
        ],
      ),
    );
  }
}
