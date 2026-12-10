import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../services/backend_sync.dart';
import '../services/otp_gateway.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'shell.dart';
import 'setup_screen.dart';

/// Login or guest choice.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(CpSpace.xxl),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - CpSpace.xxl * 2),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    const Spacer(),
                    const CpLogo(size: 76),
                    const SizedBox(height: CpSpace.xxl),
                    Text('Welcome to Cyber Potter', style: context.text.headlineMedium, textAlign: TextAlign.center),
                    const SizedBox(height: CpSpace.m),
                    Text(
                      'Learn about scams, get alerts made for you, and know what to do if something goes wrong.',
                      style: context.text.bodyLarge?.copyWith(color: cp.muted),
                      textAlign: TextAlign.center,
                    ),
                    const Spacer(),
                    const SizedBox(height: CpSpace.x3),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () =>
                            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PhoneScreen())),
                        icon: const Icon(Icons.phone_android),
                        label: const Text('Register or sign in'),
                      ),
                    ),
                    const SizedBox(height: CpSpace.m),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          context.read<AppState>().continueAsGuest();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const SetupScreen(fromApp: false)),
                          );
                        },
                        child: const Text('Explore as guest'),
                      ),
                    ),
                    const SizedBox(height: CpSpace.l),
                    Text(
                      'No email or photo needed. Basic safety help is always free.',
                      style: context.text.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PhoneScreen extends StatefulWidget {
  /// [fromApp] is true when a guest signs in from inside the app; after
  /// setup they return to where they were instead of starting over.
  const PhoneScreen({super.key, this.fromApp = false});
  final bool fromApp;

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final _nameController = TextEditingController();
  final _controller = TextEditingController();
  final _phoneFocus = FocusNode();
  String? _nameError;
  String? _error;
  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    final gateway = context.read<OtpGateway>();
    final nameError = AuthService.validateName(_nameController.text);
    final error = AuthService.phoneError(_controller.text);
    setState(() {
      _nameError = nameError;
      _error = error;
    });
    if (nameError != null || error != null) return;
    final name = AuthService.cleanName(_nameController.text);
    setState(() => _busy = true);
    try {
      final sent = await gateway.request(_controller.text);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => OtpScreen(fromApp: widget.fromApp, name: name, sent: sent)),
      );
    } on OtpError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _controller.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Scaffold(
      appBar: AppBar(title: const Text('Register or sign in')),
      body: SafeArea(
        child: AutofillGroup(
          child: ListView(
            padding: const EdgeInsets.all(CpSpace.xxl),
            children: [
              Text(
                "Enter your name and mobile number. We'll send a 6-digit code to check it's you.",
                style: context.text.bodyLarge,
              ),
              const SizedBox(height: CpSpace.xxl),
              const RequiredLabel('Your name'),
              const SizedBox(height: CpSpace.s),
              TextField(
                controller: _nameController,
                autofocus: true,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                inputFormatters: [LengthLimitingTextInputFormatter(AuthService.nameMaxLength)],
                style: context.text.titleMedium,
                decoration: cpInput(
                  context,
                  hint: 'For example, Priya Sharma',
                  errorText: _nameError,
                  prefixIcon: Icon(Icons.person_outline, color: cp.muted),
                ),
                onSubmitted: (_) => _phoneFocus.requestFocus(),
              ),
              const SizedBox(height: CpSpace.xl),
              const RequiredLabel('Mobile number'),
              const SizedBox(height: CpSpace.s),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: CpSpace.l),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cp.blueSoft,
                      borderRadius: BorderRadius.circular(CpRadius.input),
                    ),
                    child: Text('+91', style: context.text.titleMedium?.copyWith(color: cp.navy)),
                  ),
                  const SizedBox(width: CpSpace.s),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _phoneFocus,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.telephoneNumberNational],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      style: context.text.titleMedium,
                      decoration: cpInput(context, hint: '98765 43210', errorText: _error),
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CpSpace.l),
              const InfoBanner(
                "Your name personalises the app and tells an expert who they're helping. India numbers only for now. Your number is never shown to anyone, and staff only see it masked.",
              ),
              const SizedBox(height: CpSpace.xxl),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _busy ? null : _submit, child: const Text('Get OTP')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.fromApp, required this.name, required this.sent});
  final bool fromApp;

  /// The masked number, and the code when no real SMS is sent.
  final OtpSent sent;

  /// The name entered on the previous screen. Saved only once the number is verified.
  final String name;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _controller = TextEditingController();
  String? _error;
  Timer? _ticker;
  int _resendIn = 0;
  bool _busy = false;
  late OtpSent _sent = widget.sent;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    final gateway = context.read<OtpGateway>();
    _ticker?.cancel();
    _resendIn = gateway.resendAvailableIn.inSeconds;
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _resendIn = gateway.resendAvailableIn.inSeconds);
      if (_resendIn <= 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    if (_busy) return; // Duplicate-submit guard.
    final gateway = context.read<OtpGateway>();
    final sync = context.read<BackendSync?>();
    final state = context.read<AppState>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await gateway.verify(_controller.text, name: widget.name);
      final profile = result.profile;
      if (profile != null) sync?.startFrom(profile);
      state.signIn(result.maskedPhone, name: result.name);

      // Returning user with setup done on another phone: restore it and skip setup.
      if (profile != null && profile.setupComplete) {
        state.restoreProfile(
          userType: profile.userType,
          ageBand: profile.ageBand,
          institute: profile.institute,
          language: profile.language,
          notifications: profile.notifications,
          seniorMode: profile.seniorMode,
          textScale: profile.textScale,
          guardianConsent: profile.guardianConsent,
        );
        if (widget.fromApp) {
          navigator.popUntil((route) => route.isFirst);
        } else {
          navigator.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const AppShell()), (_) => false);
        }
        messenger.showSnackBar(SnackBar(content: Text('Welcome back, ${result.name.split(' ').first}.')));
        return;
      }

      final setup = MaterialPageRoute<void>(builder: (_) => SetupScreen(fromApp: widget.fromApp));
      if (widget.fromApp) {
        navigator.pushAndRemoveUntil(setup, (route) => route.isFirst);
      } else {
        navigator.pushAndRemoveUntil(setup, (route) => false);
      }
    } on OtpError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    final gateway = context.read<OtpGateway>();
    try {
      final sent = await gateway.resend();
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _error = null;
        _sent = sent;
      });
      _startCountdown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New code sent. The old code no longer works.')),
      );
    } on OtpError catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = _sent.demoCode;
    final usesServer = context.read<OtpGateway>().usesServer;
    final cp = context.cp;
    return Scaffold(
      appBar: AppBar(title: const Text('Verify your number')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(CpSpace.xxl),
          children: [
            Text(
              'Hi ${widget.name.split(' ').first}, enter the 6-digit code sent to ${_sent.maskedPhone}.',
              style: context.text.bodyLarge,
            ),
            const SizedBox(height: CpSpace.l),
            if (code != null)
              InfoBanner(
                usesServer
                    ? 'This test server sends no SMS. Your code is $code.'
                    : 'This demo build sends no SMS. Your code is $code.',
                title: usesServer ? 'Test server' : 'Demo mode',
                icon: Icons.science_outlined,
              ),
            const SizedBox(height: CpSpace.xl),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(AuthService.codeLength),
              ],
              style: context.text.headlineMedium?.copyWith(letterSpacing: 12, color: cp.navy),
              decoration: cpInput(context, hint: '••••••', errorText: _error),
              onSubmitted: (_) => _verify(),
              onChanged: (v) {
                if (v.length == AuthService.codeLength) _verify();
              },
            ),
            const SizedBox(height: CpSpace.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _verify,
                child: _busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: cp.paper),
                      )
                    : const Text('Verify'),
              ),
            ),
            const SizedBox(height: CpSpace.s),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _resendIn > 0 ? null : _resend,
                child: Text(_resendIn > 0 ? 'Resend code in ${_resendIn}s' : 'Resend code'),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child:
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Change name or number')),
            ),
          ],
        ),
      ),
    );
  }
}
