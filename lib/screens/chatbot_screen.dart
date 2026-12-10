import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../navigation.dart';
import '../services/chatbot_service.dart';
import '../services/launcher.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

class _Message {
  const _Message.user(this.text)
      : fromBot = false,
        reply = null;
  _Message.bot(BotReply this.reply)
      : fromBot = true,
        text = reply.text;

  final bool fromBot;
  final String text;
  final BotReply? reply;
}

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key, this.initialQuery});
  final String? initialQuery;

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_Message>[];
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    final bot = context.read<ChatbotService>();
    _messages.add(_Message.bot(bot.greeting()));
    final q = widget.initialQuery;
    if (q != null && q.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(q));
    }
  }

  void _send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _typing) return;
    final bot = context.read<ChatbotService>();
    setState(() {
      _messages.add(_Message.user(trimmed));
      _typing = true;
    });
    _input.clear();
    _scrollToEnd();
    Future.delayed(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      setState(() {
        _messages.add(_Message.bot(bot.respond(trimmed)));
        _typing = false;
      });
      _scrollToEnd();
    });
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _run(BotAction a) {
    switch (a.kind) {
      case BotActionKind.openItem:
        Nav.openById(context, a.value!);
      case BotActionKind.report:
        Nav.openReport(context);
      case BotActionKind.call:
        Launcher.call(context, a.value!);
      case BotActionKind.web:
        Launcher.open(context, a.value!);
      case BotActionKind.expert:
        Nav.openExpert(context);
      case BotActionKind.topic:
        Nav.openTopic(context, a.value!);
      case BotActionKind.whatHappened:
        Nav.openWhatHappened(context);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final lastBot = _messages.lastWhere((m) => m.fromBot);
    final suggestions = _typing ? const <String>[] : lastBot.reply?.suggestions ?? const <String>[];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Cyber Potter chatbot'),
            Text('Verified guidance · not the police', style: context.text.bodySmall),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: cp.blueSoft,
              padding: const EdgeInsets.symmetric(horizontal: CpSpace.gutter, vertical: CpSpace.s + 2),
              child: Text(
                "I share checked safety guidance only. I can't see your accounts or take reports. In danger? Call 112.",
                style: context.text.bodySmall?.copyWith(color: cp.ink),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(CpSpace.l),
                itemCount: _messages.length + (_typing ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == _messages.length) return const _TypingBubble();
                  final m = _messages[i];
                  return m.fromBot ? _BotBubble(reply: m.reply!, onAction: _run) : _UserBubble(m.text);
                },
              ),
            ),
            if (suggestions.isNotEmpty)
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: 4),
                  itemCount: suggestions.length,
                  separatorBuilder: (context, i) => const SizedBox(width: CpSpace.s),
                  itemBuilder: (context, i) => ActionChip(
                    label: Text(suggestions[i]),
                    onPressed: () => _send(suggestions[i]),
                    backgroundColor: cp.paper,
                    side: BorderSide(color: cp.border),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            Container(
              decoration: BoxDecoration(color: cp.paper, border: Border(top: BorderSide(color: cp.border))),
              padding: const EdgeInsets.fromLTRB(CpSpace.l, CpSpace.s, CpSpace.s, CpSpace.s),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Type what happened',
                        hintStyle: TextStyle(color: cp.muted),
                        border: InputBorder.none,
                      ),
                      onSubmitted: _send,
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Send',
                    onPressed: () => _send(_input.text),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: CpSpace.m, left: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: cp.navy,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Text(text, style: context.text.bodyMedium?.copyWith(color: cp.paper)),
      ),
    );
  }
}

class _BotBubble extends StatelessWidget {
  const _BotBubble({required this.reply, required this.onAction});
  final BotReply reply;
  final void Function(BotAction) onAction;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final bg = reply.escalate ? cp.warmSoft : cp.paper;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: CpSpace.m, right: 32),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: reply.escalate ? Colors.transparent : cp.border),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (reply.escalate) ...[
              Row(children: [
                Icon(Icons.priority_high_rounded, size: 18, color: cp.warm),
                const SizedBox(width: 4),
                Text('Please get official help', style: context.text.labelMedium?.copyWith(color: cp.warm)),
              ]),
              const SizedBox(height: CpSpace.s),
            ],
            Text(reply.text, style: context.text.bodyMedium),
            for (final b in reply.bullets)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('•  ', style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Expanded(child: Text(b, style: context.text.bodyMedium)),
                ]),
              ),
            if (reply.actions.isNotEmpty) ...[
              const SizedBox(height: CpSpace.m),
              Wrap(
                spacing: CpSpace.s,
                runSpacing: CpSpace.s,
                children: [
                  for (final (i, a) in reply.actions.indexed)
                    i == 0 && (reply.escalate || a.kind == BotActionKind.call)
                        ? FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => onAction(a),
                            child: Text(a.label),
                          )
                        : OutlinedButton(
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => onAction(a),
                            child: Text(a.label),
                          ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: CpSpace.m),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: cp.paper,
          border: Border.all(color: cp.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text('Checking our guidance…', style: context.text.bodySmall),
      ),
    );
  }
}
