import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/institute.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/institute_picker.dart';
import 'shell.dart';

enum _Step { language, userType, institute, age, preferences }

/// Language → (registered: user type → institute → age group) →
/// notifications and accessibility. The institute is required for registered
/// users; every other step can be skipped with sensible defaults, and
/// everything can be changed later in Profile.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.fromApp});
  final bool fromApp;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final List<_Step> _steps;
  int _index = 0;

  late String _language;
  UserType? _userType;
  InstituteCategory? _instCategory;
  Institute? _institute;
  AgeBand? _age;
  bool _consent = false;
  late NotificationFrequency _notifications;
  late bool _senior;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    _steps = s.isSignedIn
        ? const [_Step.language, _Step.userType, _Step.institute, _Step.age, _Step.preferences]
        : const [_Step.language, _Step.preferences];
    _language = s.language;
    _userType = s.userType;
    _institute = s.institute;
    _instCategory = s.institute?.category;
    _age = s.ageBand;
    _consent = s.guardianConsent;
    _notifications = s.notifications;
    _senior = s.seniorMode;
  }

  _Step get _step => _steps[_index];
  bool get _isLast => _index == _steps.length - 1;
  bool get _canContinue => switch (_step) {
        _Step.institute => _institute != null,
        _Step.age => !((_age?.isMinor ?? false) && !_consent),
        _ => true,
      };

  bool get _canSkip => _step != _Step.institute;

  void _next() {
    if (!_canContinue) return;
    if (_step == _Step.userType && _institute == null) {
      _instCategory ??= InstituteCategory.suggestedFor(_userType);
    }
    if (_isLast) {
      _finish();
    } else {
      setState(() => _index++);
    }
  }

  void _skip() {
    setState(() {
      switch (_step) {
        case _Step.language:
          _language = 'en';
        case _Step.userType:
          _userType = null;
        case _Step.institute:
          return; // Required: can't be skipped.
        case _Step.age:
          _age = null;
          _consent = false;
        case _Step.preferences:
          _notifications = NotificationFrequency.importantOnly;
      }
    });
    _next();
  }

  void _finish() {
    context.read<AppState>().completeSetup(
          language: _language,
          userType: _userType,
          institute: _institute,
          ageBand: _age,
          guardianConsent: _consent,
          notifications: _notifications,
          seniorMode: _senior,
        );
    if (widget.fromApp) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("You're signed in. Your feed now matches your choices.")),
      );
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const AppShell()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: _index > 0
            ? IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _index--),
              )
            : null,
        title: Text('Step ${_index + 1} of ${_steps.length}'),
        actions: [if (_canSkip) TextButton(onPressed: _skip, child: const Text('Skip'))],
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: (_index + 1) / _steps.length, minHeight: 3),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(CpSpace.xxl),
                children: switch (_step) {
                  _Step.language => _languageStep(context),
                  _Step.userType => _userTypeStep(context),
                  _Step.institute => _instituteStep(context),
                  _Step.age => _ageStep(context),
                  _Step.preferences => _preferencesStep(context),
                },
              ),
            ),
            if (_step == _Step.institute && _institute == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: CpSpace.xxl),
                child: Text('Choose your institute to continue.', style: context.text.bodySmall),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(CpSpace.xxl, CpSpace.s, CpSpace.xxl, CpSpace.xl),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _canContinue ? _next : null,
                  child: Text(_isLast ? 'Start using Cyber Potter' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _header(BuildContext context, String title, String subtitle) => [
        Text(title, style: context.text.headlineMedium),
        const SizedBox(height: CpSpace.s),
        Text(subtitle, style: context.text.bodyMedium?.copyWith(color: context.cp.muted)),
        const SizedBox(height: CpSpace.xxl),
      ];

  List<Widget> _languageStep(BuildContext context) => [
        ..._header(
          context,
          'Choose your language',
          'You can change this any time. Anything not yet translated is shown in English.',
        ),
        for (final lang in AppLanguage.values)
          Padding(
            padding: const EdgeInsets.only(bottom: CpSpace.s),
            child: OptionTile(
              label: lang.nativeName,
              description: lang == AppLanguage.en ? null : lang.englishName,
              selected: _language == lang.code,
              onTap: () => setState(() => _language = lang.code),
            ),
          ),
      ];

  List<Widget> _userTypeStep(BuildContext context) => [
        ..._header(
          context,
          'Which best describes you?',
          "We use this to show content that fits you. It's never shown to anyone.",
        ),
        for (final type in UserType.values)
          Padding(
            padding: const EdgeInsets.only(bottom: CpSpace.s),
            child: OptionTile(
              label: type.label,
              description: type.description,
              selected: _userType == type,
              onTap: () => setState(() {
                _userType = type;
                if (type == UserType.senior) _senior = true;
              }),
            ),
          ),
      ];

  List<Widget> _instituteStep(BuildContext context) => [
        ..._header(
          context,
          'Where do you study or work?',
          'This is required. Pick a category, then search for your school, college or workplace. It helps us share safety tips for your institute.',
        ),
        InstitutePicker(
          category: _instCategory,
          selected: _institute,
          autofocus: _instCategory != null && _institute == null,
          onChanged: (category, institute) => setState(() {
            _instCategory = category;
            _institute = institute;
          }),
        ),
        const SizedBox(height: CpSpace.xl),
        Text(
          'Suggestions come from Google Places through our server. This demo build uses a sample list of Indian institutes.',
          style: context.text.bodySmall,
        ),
      ];

  List<Widget> _ageStep(BuildContext context) {
    final cp = context.cp;
    return [
      ..._header(context, 'Your age group', 'We use age groups, never your date of birth.'),
      LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth - CpSpace.s) / 2;
        return Wrap(
          spacing: CpSpace.s,
          runSpacing: CpSpace.s,
          children: [
            for (final band in AgeBand.values)
              SizedBox(
                width: width,
                child: OptionTile(
                  label: band.label,
                  selected: _age == band,
                  onTap: () => setState(() => _age = band),
                ),
              ),
          ],
        );
      }),
      if (_age?.isMinor ?? false) ...[
        const SizedBox(height: CpSpace.xl),
        const InfoBanner(
          "If you're under 18, please check with a parent or guardian before signing up. Your name and institute are never shown to other users.",
          title: 'A note for under-18s',
        ),
        const SizedBox(height: CpSpace.s),
        CpCard(
          onTap: () => setState(() => _consent = !_consent),
          padding: const EdgeInsets.symmetric(horizontal: CpSpace.s, vertical: CpSpace.xs),
          child: Row(
            children: [
              Checkbox(value: _consent, onChanged: (v) => setState(() => _consent = v ?? false)),
              Expanded(
                child: Text(
                  'A parent or guardian knows I am using Cyber Potter',
                  style: context.text.bodyMedium?.copyWith(color: cp.navy),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _preferencesStep(BuildContext context) => [
        ..._header(context, 'How often should we alert you?', 'Urgent scam alerts are always shown in the app.'),
        for (final f in NotificationFrequency.values)
          Padding(
            padding: const EdgeInsets.only(bottom: CpSpace.s),
            child: OptionTile(
              label: f.label,
              description: f.description,
              selected: _notifications == f,
              onTap: () => setState(() => _notifications = f),
            ),
          ),
        const SizedBox(height: CpSpace.xl),
        Text('Easier to read', style: context.text.titleLarge),
        const SizedBox(height: CpSpace.s),
        CpCard(
          onTap: () => setState(() => _senior = !_senior),
          child: Row(
            children: [
              const IconBubble(Icons.format_size, size: 40),
              const SizedBox(width: CpSpace.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Senior Safety Mode', style: context.text.titleSmall?.copyWith(color: context.cp.navy)),
                    const SizedBox(height: 2),
                    Text('Larger text, higher contrast and fewer things on each screen.',
                        style: context.text.bodySmall),
                  ],
                ),
              ),
              Switch(value: _senior, onChanged: (v) => setState(() => _senior = v)),
            ],
          ),
        ),
      ];
}
