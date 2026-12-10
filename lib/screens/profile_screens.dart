import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/institute.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/backend_sync.dart';
import '../navigation.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/institute_picker.dart';
import 'admin_screens.dart';
import 'splash_screen.dart';

const _avatars = ['🦉', '🐯', '🐼', '🦊', '🐬', '🐢', '🚀', '🌟', '🎧', '🎮', '📚', '🌱'];

/// Picks one option from a list in a bottom sheet.
Future<T?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<T> options,
  required String Function(T) label,
  String? Function(T)? description,
  T? selected,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(CpSpace.xl, 0, CpSpace.xl, CpSpace.xl),
          children: [
            Text(title, style: sheet.text.headlineSmall),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle, style: sheet.text.bodySmall),
            ],
            const SizedBox(height: CpSpace.l),
            for (final o in options)
              Padding(
                padding: const EdgeInsets.only(bottom: CpSpace.s),
                child: OptionTile(
                  label: label(o),
                  description: description?.call(o),
                  selected: o == selected,
                  onTap: () => Navigator.of(sheet).pop(o),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _pickLanguage(BuildContext context, AppState s) async {
    final lang = await showOptionSheet<AppLanguage>(
      context,
      title: 'Language',
      subtitle: 'Anything not yet translated is shown in English.',
      options: AppLanguage.values,
      label: (l) => l.nativeName,
      description: (l) => l == AppLanguage.en ? null : l.englishName,
      selected: s.appLanguage,
    );
    if (lang != null) s.setLanguage(lang.code);
  }

  Future<void> _pickType(BuildContext context, AppState s) async {
    final type = await showOptionSheet<UserType>(
      context,
      title: 'I am a…',
      options: UserType.values,
      label: (t) => t.label,
      description: (t) => t.description,
      selected: s.userType,
    );
    if (type != null) s.setUserType(type);
  }

  Future<void> _editName(BuildContext context, AppState s) async {
    final name = await showDialog<String>(context: context, builder: (_) => _NameDialog(initial: s.name ?? ''));
    if (name == null || !context.mounted) return;
    s.setName(name);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name saved.')));
  }

  Future<void> _pickAge(BuildContext context, AppState s) async {
    final band = await showOptionSheet<AgeBand>(
      context,
      title: 'Age group',
      subtitle: 'We never ask for your date of birth.',
      options: AgeBand.values,
      label: (a) => a.label,
      selected: s.ageBand,
    );
    if (band != null) s.setAgeBand(band);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cp = context.cp;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          CpCard(
            padding: const EdgeInsets.all(CpSpace.xl),
            child: Row(children: [
              AvatarCircle(emoji: s.avatar, colorIndex: s.avatarColor, size: 72),
              const SizedBox(width: CpSpace.l),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.isSignedIn ? (s.name ?? 'Signed in') : 'Guest', style: context.text.headlineSmall),
                  const SizedBox(height: 2),
                  Text(s.isSignedIn ? s.maskedPhone! : 'Sign in to save your preferences',
                      style: context.text.bodySmall),
                  const SizedBox(height: CpSpace.s),
                  TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
                    onPressed: () =>
                        showModalBottomSheet<void>(context: context, builder: (_) => const _AvatarPicker()),
                    child: const Text('Change avatar'),
                  ),
                ]),
              ),
            ]),
          ),
          if (!s.isSignedIn) ...[
            const SizedBox(height: CpSpace.m),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () => Nav.openSignIn(context), child: const Text('Sign in with mobile number')),
            ),
          ],
          const SectionHeader('Your preferences', subtitle: 'Used to personalise the app. Never shown to other users.'),
          _PrefRow(
              icon: Icons.translate_rounded,
              label: 'Language',
              value: s.appLanguage.nativeName,
              onTap: () => _pickLanguage(context, s)),
          if (s.isSignedIn) ...[
            const SizedBox(height: CpSpace.s),
            _PrefRow(
                icon: Icons.badge_outlined,
                label: 'Name',
                value: s.name ?? 'Required',
                onTap: () => _editName(context, s)),
            const SizedBox(height: CpSpace.s),
            _PrefRow(
              icon: Icons.school_outlined,
              label: 'Institute',
              value: s.institute == null ? 'Required' : '',
              detail: s.institute?.name,
              onTap: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const InstituteSettingsScreen())),
            ),
            const SizedBox(height: CpSpace.s),
            _PrefRow(
                icon: Icons.person_outline,
                label: 'I am a',
                value: s.userType?.label ?? 'Not set',
                onTap: () => _pickType(context, s)),
            const SizedBox(height: CpSpace.s),
            _PrefRow(
                icon: Icons.cake_outlined,
                label: 'Age group',
                value: s.ageBand?.label ?? 'Not set',
                onTap: () => _pickAge(context, s)),
          ],
          const SectionHeader('More'),
          if (s.isSignedIn) ...[
            _PrefRow(
                icon: Icons.inbox_outlined,
                label: 'My expert requests',
                value: '${s.requests.length}',
                onTap: () => Nav.openMyRequests(context)),
            const SizedBox(height: CpSpace.s),
          ],
          _PrefRow(
            icon: Icons.settings_outlined,
            label: 'Settings',
            value: '',
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
          ),
          const SizedBox(height: CpSpace.s),
          _PrefRow(
            icon: Icons.info_outline,
            label: 'About Cyber Potter',
            value: '',
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AboutScreen())),
          ),
          if (s.isSignedIn) ...[
            const SizedBox(height: CpSpace.xl),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  s.signOut();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("You're signed out. Basic safety help is still here.")),
                  );
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
            ),
          ],
          const SizedBox(height: CpSpace.l),
          Text(
            'We never collect your email, photo or exact location.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: cp.muted),
          ),
        ],
      ),
    );
  }
}

class _PrefRow extends StatelessWidget {
  const _PrefRow({required this.icon, required this.label, required this.value, required this.onTap, this.detail});
  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return CpCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: CpSpace.m),
      child: Row(children: [
        IconBubble(icon, size: 36),
        const SizedBox(width: CpSpace.m),
        Expanded(
          child: detail == null
              ? Text(label, style: context.text.titleSmall?.copyWith(color: cp.navy))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: context.text.titleSmall?.copyWith(color: cp.navy)),
                  const SizedBox(height: 2),
                  Text(detail!, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                ]),
        ),
        if (value.isNotEmpty) Text(value, style: context.text.bodyMedium?.copyWith(color: cp.muted)),
        const SizedBox(width: 4),
        Icon(Icons.chevron_right_rounded, color: cp.navy),
      ]),
    );
  }
}

class _AvatarPicker extends StatefulWidget {
  const _AvatarPicker();

  @override
  State<_AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends State<_AvatarPicker> {
  late String _emoji = context.read<AppState>().avatar;
  late int _color = context.read<AppState>().avatarColor;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(CpSpace.xl, 0, CpSpace.xl, CpSpace.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Choose your avatar', style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text('Profiles use avatars, never photos.', style: context.text.bodySmall),
          const SizedBox(height: CpSpace.l),
          Center(child: AvatarCircle(emoji: _emoji, colorIndex: _color, size: 88)),
          const SizedBox(height: CpSpace.l),
          Wrap(spacing: CpSpace.s, runSpacing: CpSpace.s, children: [
            for (final e in _avatars)
              Semantics(
                selected: e == _emoji,
                button: true,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _emoji = e),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: e == _emoji ? cp.spark : Colors.transparent, width: 2),
                    ),
                    child: AvatarCircle(emoji: e, colorIndex: _color, size: 48),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: CpSpace.l),
          Text('Background', style: context.text.titleSmall),
          const SizedBox(height: CpSpace.s),
          Wrap(spacing: CpSpace.s, children: [
            for (var i = 0; i < CpColors.avatarBackgrounds.length; i++)
              Semantics(
                selected: i == _color,
                button: true,
                label: 'Background ${i + 1}',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _color = i),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: CpColors.avatarBackgrounds[i],
                      shape: BoxShape.circle,
                      border: Border.all(color: i == _color ? cp.spark : cp.border, width: i == _color ? 3 : 1),
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: CpSpace.xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                context.read<AppState>().setAvatar(_emoji, _color);
                Navigator.of(context).pop();
              },
              child: const Text('Save avatar'),
            ),
          ),
        ]),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmDelete(BuildContext context) async {
    final state = context.read<AppState>();
    final sync = context.read<BackendSync?>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This removes your profile, preferences and expert requests. You can still use Cyber Potter as a guest.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: dialog.cp.warm),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (sync != null) {
      try {
        await sync.deleteAccount();
      } on ApiException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text("Your account wasn't deleted. ${e.message}")));
        return;
      }
    }
    await state.deleteAccount();
    navigator.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const SplashScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final cp = context.cp;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          Text('Changing settings never removes access to basic help.', style: context.text.bodySmall),
          const SectionHeader('Accessibility'),
          CpCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Senior Safety Mode', style: context.text.titleMedium?.copyWith(color: cp.navy)),
                    const SizedBox(height: 2),
                    Text('Larger text, higher contrast and a simpler Home screen.', style: context.text.bodySmall),
                  ]),
                ),
                Switch(value: s.seniorMode, onChanged: s.setSeniorMode),
              ]),
              const Divider(height: CpSpace.x3),
              Text('Text size', style: context.text.titleMedium?.copyWith(color: cp.navy)),
              Row(children: [
                const Text('A', style: TextStyle(fontSize: 14)),
                Expanded(
                  child: Slider(
                    value: s.textScale,
                    min: 0.9,
                    max: 1.4,
                    divisions: 5,
                    label: '${(s.textScale * 100).round()}%',
                    onChanged: s.setTextScale,
                  ),
                ),
                const Text('A', style: TextStyle(fontSize: 24)),
              ]),
              Text('This is how text will look.', style: context.text.bodyMedium),
            ]),
          ),
          const SectionHeader('Notifications'),
          CpCard(
            onTap: () async {
              final f = await showOptionSheet<NotificationFrequency>(
                context,
                title: 'How often should we alert you?',
                options: NotificationFrequency.values,
                label: (f) => f.label,
                description: (f) => f.description,
                selected: s.notifications,
              );
              if (f != null) s.setNotifications(f);
            },
            child: Row(children: [
              const IconBubble(Icons.notifications_none_rounded, size: 36),
              const SizedBox(width: CpSpace.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Alert frequency', style: context.text.titleSmall?.copyWith(color: cp.navy)),
                  Text(s.notifications.label, style: context.text.bodySmall),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: cp.navy),
            ]),
          ),
          const SectionHeader('Privacy'),
          const InfoBanner(
            'We keep only what we need. If you register: your name, a masked mobile number, your institute, age group and user type. For everyone: language and settings. No email, photo, contacts or location. Guest usage is counted only in totals.',
            title: 'What we store',
            icon: Icons.privacy_tip_outlined,
          ),
          if (s.isSignedIn) ...[
            const SectionHeader('Account'),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  s.signOut();
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
            ),
            const SizedBox(height: CpSpace.s),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: cp.warm),
                onPressed: () => _confirmDelete(context),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete my account'),
              ),
            ),
          ] else ...[
            const SectionHeader('Data on this device'),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: cp.warm),
                onPressed: () => _confirmDelete(context),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Clear my data and start again'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  void _save() {
    final error = AuthService.validateName(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(AuthService.cleanName(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Your name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        autofillHints: const [AutofillHints.name],
        maxLength: AuthService.nameMaxLength,
        decoration: cpInput(context, hint: 'For example, Priya Sharma', errorText: _error),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// Change the institute. It can be changed but not removed, because it's
/// required for registered users.
class InstituteSettingsScreen extends StatefulWidget {
  const InstituteSettingsScreen({super.key});

  @override
  State<InstituteSettingsScreen> createState() => _InstituteSettingsScreenState();
}

class _InstituteSettingsScreenState extends State<InstituteSettingsScreen> {
  late Institute? _selected = context.read<AppState>().institute;
  late InstituteCategory? _category =
      _selected?.category ?? InstituteCategory.suggestedFor(context.read<AppState>().userType);

  void _save() {
    final selected = _selected;
    if (selected == null) return;
    context.read<AppState>().setInstitute(selected);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Institute saved.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your institute')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(CpSpace.xxl),
              children: [
                Text('Where do you study or work?', style: context.text.headlineMedium),
                const SizedBox(height: CpSpace.s),
                Text(
                  'Required. You can change it any time, for example when you move school or start a new job.',
                  style: context.text.bodyMedium?.copyWith(color: context.cp.muted),
                ),
                const SizedBox(height: CpSpace.xxl),
                InstitutePicker(
                  category: _category,
                  selected: _selected,
                  onChanged: (c, i) => setState(() {
                    _category = c;
                    _selected = i;
                  }),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(CpSpace.xxl, CpSpace.s, CpSpace.xxl, CpSpace.xl),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: _selected == null ? null : _save, child: const Text('Save')),
            ),
          ),
        ]),
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    Widget block(String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: CpSpace.m),
          child: CpCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.text.titleLarge),
              const SizedBox(height: CpSpace.s),
              Text(body, style: context.text.bodyMedium),
            ]),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('About Cyber Potter')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, 0, CpSpace.gutter, CpSpace.x3),
        children: [
          const Center(child: CpLogo(size: 72)),
          const SizedBox(height: CpSpace.l),
          Text(
            'Student-led. Expert-backed.',
            textAlign: TextAlign.center,
            style: context.text.headlineSmall,
          ),
          const SizedBox(height: CpSpace.s),
          Text(
            '"I understand what the threat is, I know how to protect myself, and I know what to do next."',
            textAlign: TextAlign.center,
            style: context.text.bodyLarge?.copyWith(color: cp.muted, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: CpSpace.xxl),
          block(
            'Our mission',
            'To make cybersecurity awareness a basic life skill, so every internet user can understand online threats, protect themselves and respond confidently when something goes wrong.',
          ),
          block(
            'Who we are',
            "Cyber Potter is a student-led cyber-safety initiative from India. Because we're young, we know how students actually use social media, games and messaging. We work with experienced cybersecurity professionals so our guidance is accurate.",
          ),
          block(
            'How we check our content',
            'Every alert, tip and guide is reviewed by our expert team before it goes live, and time-sensitive alerts are reviewed regularly. Older guidance is updated or withdrawn.',
          ),
          block(
            'Important',
            "Cyber Potter is not a government body or the police. We don't take official reports. Our chatbot shares checked guidance only and does not replace professionals. For official help, use 1930, cybercrime.gov.in or 112.",
          ),
          block(
            'For schools',
            'We run awareness workshops for students, teachers, parents and school staff, tailored by age group. Ask your school to get in touch.',
          ),
          const SizedBox(height: CpSpace.l),
          Center(child: Text('Version 1.0.0 (MVP)', style: context.text.bodySmall)),
          const SizedBox(height: CpSpace.s),
          Center(
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminScreen())),
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('Staff: admin panel (demo)'),
            ),
          ),
        ],
      ),
    );
  }
}
