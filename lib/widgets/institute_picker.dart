import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/institute.dart';
import '../services/institute_search.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Category chips, then a search box with suggestions from Google Places
/// (through our server). If the institute isn't listed, the user can save
/// what they typed. Picking an institute is required, so there is no
/// "none" option.
class InstitutePicker extends StatefulWidget {
  const InstitutePicker({
    super.key,
    required this.category,
    required this.selected,
    required this.onChanged,
    this.autofocus = false,
  });

  final InstituteCategory? category;
  final Institute? selected;
  final void Function(InstituteCategory? category, Institute? selected) onChanged;
  final bool autofocus;

  @override
  State<InstitutePicker> createState() => _InstitutePickerState();
}

class _InstitutePickerState extends State<InstitutePicker> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  List<InstituteSuggestion> _results = const [];
  bool _loading = false;
  int _query = 0;

  String get _text => _controller.text.trim();

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _pickCategory(InstituteCategory c) {
    final keep = widget.selected?.category == c ? widget.selected : null;
    widget.onChanged(c, keep);
    if (keep == null) {
      _controller.clear();
      setState(() => _results = const []);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  void _onType(String _) {
    _debounce?.cancel();
    setState(() {});
    if (_text.length < InstituteSearch.minQueryLength) {
      setState(() {
        _results = const [];
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), _search);
  }

  Future<void> _search() async {
    final category = widget.category;
    if (category == null) return;
    final id = ++_query;
    setState(() => _loading = true);
    final search = context.read<InstituteSearch>();
    List<InstituteSuggestion> results;
    try {
      results = await search.suggest(_text, category);
    } catch (_) {
      results = const []; // Offline or Places is down: typing still works.
    }
    if (!mounted || id != _query) return;
    setState(() {
      _results = results;
      _loading = false;
    });
  }

  void _pick(InstituteSuggestion s) {
    _focus.unfocus();
    widget.onChanged(widget.category, s.toInstitute());
  }

  void _useTyped() {
    final category = widget.category;
    if (category == null || _text.isEmpty) return;
    _focus.unfocus();
    widget.onChanged(category, Institute(category: category, name: _text, custom: true));
  }

  void _change() {
    _controller.text = widget.selected?.name ?? '';
    widget.onChanged(widget.category, null);
    _onType(_controller.text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final category = widget.category;
    final selected = widget.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          label: 'Institute category',
          child: Wrap(spacing: CpSpace.s, runSpacing: CpSpace.s, children: [
            for (final c in InstituteCategory.values)
              SelectPill(label: c.label, selected: c == category, onTap: () => _pickCategory(c)),
          ]),
        ),
        const SizedBox(height: CpSpace.xl),
        if (category == null)
          Text('Choose a category to search.', style: context.text.bodySmall)
        else if (selected != null)
          _SelectedCard(institute: selected, onChange: _change)
        else ...[
          Text('Institute name', style: context.text.titleSmall?.copyWith(color: cp.navy)),
          const SizedBox(height: CpSpace.s),
          TextField(
            controller: _controller,
            focusNode: _focus,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.search,
            textCapitalization: TextCapitalization.words,
            autocorrect: false,
            decoration: cpInput(
              context,
              hint: category.searchHint,
              prefixIcon: Icon(Icons.search_rounded, color: cp.muted),
            ),
            onChanged: _onType,
            onSubmitted: (_) {
              if (_results.isNotEmpty) {
                _pick(_results.first);
              } else {
                _useTyped();
              }
            },
          ),
          const SizedBox(height: CpSpace.s),
          if (_text.length < InstituteSearch.minQueryLength)
            Text('Type at least ${InstituteSearch.minQueryLength} letters to see suggestions.',
                style: context.text.bodySmall)
          else
            _Suggestions(
              query: _text,
              results: _results,
              loading: _loading,
              onPick: _pick,
              onUseTyped: _useTyped,
            ),
        ],
      ],
    );
  }
}

class _SelectedCard extends StatelessWidget {
  const _SelectedCard({required this.institute, required this.onChange});
  final Institute institute;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final meta = [institute.city, institute.category.label, if (institute.custom) 'typed by you'].whereType<String>();
    return CpCard(
      borderColor: cp.spark,
      child: Row(children: [
        IconBubble(institute.category == InstituteCategory.work ? Icons.work_outline : Icons.school_outlined, size: 40),
        const SizedBox(width: CpSpace.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(institute.name, style: context.text.titleSmall?.copyWith(color: cp.navy)),
            const SizedBox(height: 2),
            Text(meta.join(' · '), style: context.text.bodySmall),
          ]),
        ),
        TextButton(onPressed: onChange, child: const Text('Change')),
      ]),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.query,
    required this.results,
    required this.loading,
    required this.onPick,
    required this.onUseTyped,
  });

  final String query;
  final List<InstituteSuggestion> results;
  final bool loading;
  final ValueChanged<InstituteSuggestion> onPick;
  final VoidCallback onUseTyped;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return CpCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (loading && results.isEmpty)
          const Padding(
            padding: EdgeInsets.all(CpSpace.l),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          )
        else if (results.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(CpSpace.l, CpSpace.l, CpSpace.l, CpSpace.s),
            child: Text('No matches for “$query”.', style: context.text.bodyMedium?.copyWith(color: cp.muted)),
          ),
        for (final r in results)
          _Row(
            title: _highlight(context, r.name, query),
            subtitle: '${r.city}, India',
            onTap: () => onPick(r),
          ),
        if (results.isNotEmpty) Divider(height: 1, color: cp.border),
        _Row(
          title: Text('Use “$query”', style: context.text.titleSmall?.copyWith(color: cp.navy)),
          subtitle: 'Not listed? Save it as you typed it.',
          leading: Icons.edit_outlined,
          onTap: onUseTyped,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(CpSpace.l, 0, CpSpace.l, CpSpace.s),
          child: Align(
            alignment: Alignment.centerRight,
            // Google requires this attribution next to Places suggestions.
            child: Text('powered by Google', style: context.text.labelSmall?.copyWith(color: cp.muted)),
          ),
        ),
      ]),
    );
  }

  static Widget _highlight(BuildContext context, String name, String query) {
    final base = context.text.titleSmall?.copyWith(color: context.cp.navy, fontWeight: FontWeight.w500);
    final terms = query.toLowerCase().split(RegExp(r'\s+')).where((t) => t.length > 1).toList();
    if (terms.isEmpty) return Text(name, style: base);
    final pattern = RegExp(
      '(^|[^a-z0-9])(${terms.map(RegExp.escape).join('|')})',
      caseSensitive: false,
    );
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in pattern.allMatches(name)) {
      final start = m.start + m.group(1)!.length;
      final end = start + m.group(2)!.length;
      if (start > last) spans.add(TextSpan(text: name.substring(last, start)));
      spans.add(TextSpan(text: name.substring(start, end), style: const TextStyle(fontWeight: FontWeight.w800)));
      last = end;
    }
    if (last < name.length) spans.add(TextSpan(text: name.substring(last)));
    return Text.rich(TextSpan(style: base, children: spans));
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.subtitle, required this.onTap, this.leading});
  final Widget title;
  final String subtitle;
  final VoidCallback onTap;
  final IconData? leading;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: CpSpace.m),
          child: Row(children: [
            Icon(leading ?? Icons.place_outlined, size: 20, color: cp.muted),
            const SizedBox(width: CpSpace.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                title,
                const SizedBox(height: 2),
                Text(subtitle, style: context.text.bodySmall),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
