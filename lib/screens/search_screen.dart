import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../data/topics.dart';
import '../navigation.dart';
import '../services/search_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/content_cards.dart';

const _popular = [
  'Shared OTP',
  'Hacked account',
  'Fake job offer',
  'Bullying',
  'UPI refund',
  'Digital arrest',
  'Fake profile'
];

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery});
  final String? initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _controller = TextEditingController(text: widget.initialQuery ?? '');

  void _set(String q) {
    _controller.text = q;
    _controller.selection = TextSelection.collapsed(offset: q.length);
    setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = context.watch<ContentRepository>();
    final search = context.read<SearchService>();
    final query = _controller.text.trim();
    final results = query.isEmpty
        ? const <SearchResult>[]
        : search.search(query, repo.visible(state.viewer), language: state.language);
    final cp = context.cp;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          style: context.text.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Describe it in your own words',
            hintStyle: TextStyle(color: cp.muted),
            border: InputBorder.none,
          ),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          if (query.isNotEmpty)
            IconButton(tooltip: 'Clear', icon: const Icon(Icons.close_rounded), onPressed: () => _set('')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CpSpace.gutter, CpSpace.s, CpSpace.gutter, CpSpace.x3),
        children: [
          if (query.isEmpty) ...[
            Text('Popular searches', style: context.text.titleLarge),
            const SizedBox(height: CpSpace.m),
            Wrap(spacing: CpSpace.s, runSpacing: CpSpace.s, children: [
              for (final p in _popular) SelectPill(label: p, selected: false, onTap: () => _set(p)),
            ]),
            const SectionHeader('Browse topics'),
            TwoColumnWrap(children: [for (final t in topics) TopicTile(t)]),
          ] else if (results.isEmpty) ...[
            EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No results for "$query"',
              message: 'Try simpler words, like "OTP", "hacked" or "job". Or let us help another way:',
              actions: [
                FilledButton.icon(
                  onPressed: () => Nav.openChat(context, query: query),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Ask the chatbot'),
                ),
                OutlinedButton(
                  onPressed: () => Nav.openWhatHappened(context),
                  child: const Text('Something happened? Get help'),
                ),
              ],
            ),
            const SectionHeader('Or browse a topic'),
            TwoColumnWrap(children: [for (final t in topics.take(6)) TopicTile(t)]),
          ] else ...[
            Text(
              '${results.length} result${results.length == 1 ? '' : 's'}',
              style: context.text.bodySmall,
            ),
            const SizedBox(height: CpSpace.m),
            CardList(children: [
              for (final r in results)
                if (r.topic case final topic?) _TopicResult(topic) else ItemTile(r.item!),
            ]),
            const SizedBox(height: CpSpace.xl),
            Center(
              child: TextButton.icon(
                onPressed: () => Nav.openChat(context, query: query),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text("Didn't find it? Ask the chatbot"),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TopicResult extends StatelessWidget {
  const _TopicResult(this.topic);
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return CpCard(
      onTap: () => Nav.openTopic(context, topic.id),
      child: Row(children: [
        IconBubble(topic.icon),
        const SizedBox(width: CpSpace.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Pill('Topic'),
            const SizedBox(height: 6),
            Text(topic.name, style: context.text.titleMedium?.copyWith(color: cp.navy)),
            Text(topic.description, style: context.text.bodySmall),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: cp.navy),
      ]),
    );
  }
}
