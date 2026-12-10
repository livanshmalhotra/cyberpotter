import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../data/topics.dart';
import '../navigation.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

/// Cyber Shorts: short captioned stories that advance on their own.
/// Captions are always on. When the CMS supplies a video file, a video player
/// can replace the caption frames without changing the screen's flow.
class ShortPlayerScreen extends StatefulWidget {
  const ShortPlayerScreen({super.key, required this.itemId});
  final String itemId;

  @override
  State<ShortPlayerScreen> createState() => _ShortPlayerScreenState();
}

class _ShortPlayerScreenState extends State<ShortPlayerScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _progress;
  int _frame = 0;
  int _frameCount = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(vsync: this, duration: const Duration(milliseconds: 3800))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _next();
      });
    _progress.forward();
  }

  void _next() {
    if (_frame < _frameCount - 1) {
      setState(() => _frame++);
      _progress.forward(from: 0);
    } else {
      _progress.value = 1;
      setState(() => _done = true);
    }
  }

  void _previous() {
    setState(() {
      _done = false;
      if (_frame > 0) _frame--;
    });
    _progress.forward(from: 0);
  }

  void _togglePause() {
    if (_done) return _replay();
    setState(() {
      if (_progress.isAnimating) {
        _progress.stop();
      } else {
        _progress.forward();
      }
    });
  }

  void _replay() {
    setState(() {
      _frame = 0;
      _done = false;
    });
    _progress.forward(from: 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final state = context.watch<AppState>();
    final item = context.watch<ContentRepository>().byId(widget.itemId);
    if (item == null || !context.read<ContentRepository>().isVisibleTo(item, state.viewer)) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.videocam_off_outlined,
          title: "This short isn't available any more",
          message: 'It may have been updated or withdrawn.',
        ),
      );
    }
    final t = item.textFor(state.language);
    final frames = t.frames.isEmpty ? [t.summary] : t.frames;
    _frameCount = frames.length;
    final frame = _frame.clamp(0, frames.length - 1);
    final onDark = cp.paper;
    final topic = topicById(item.categoryId);

    return Scaffold(
      backgroundColor: cp.navy,
      appBar: AppBar(
        backgroundColor: cp.navy,
        foregroundColor: onDark,
        title: Text('Cyber Short', style: context.text.titleLarge?.copyWith(color: onDark)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CpSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedBuilder(
                animation: _progress,
                builder: (context, _) => Row(
                  children: [
                    for (var i = 0; i < frames.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              minHeight: 4,
                              value: i < frame ? 1 : (i == frame ? _progress.value : 0),
                              color: onDark,
                              backgroundColor: onDark.withValues(alpha: 0.25),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: CpSpace.l),
              Text(t.title, style: context.text.titleLarge?.copyWith(color: onDark)),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => d.localPosition.dx < constraints.maxWidth / 3 ? _previous() : _next(),
                    child: Center(
                      child: _done
                          ? _EndCard(
                              onReplay: _replay,
                              onLearnMore: topic == null ? null : () => Nav.openTopic(context, topic.id),
                            )
                          : AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  frames[frame],
                                  key: ValueKey(frame),
                                  textAlign: TextAlign.center,
                                  style: context.text.headlineMedium?.copyWith(color: onDark, height: 1.35),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous',
                    onPressed: _previous,
                    icon: Icon(Icons.skip_previous_rounded, color: onDark, size: 32),
                  ),
                  const SizedBox(width: CpSpace.l),
                  IconButton.filled(
                    tooltip: _done ? 'Replay' : (_progress.isAnimating ? 'Pause' : 'Play'),
                    style: IconButton.styleFrom(
                        backgroundColor: onDark, foregroundColor: cp.navy, minimumSize: const Size(60, 60)),
                    onPressed: _togglePause,
                    icon: Icon(
                      _done
                          ? Icons.replay_rounded
                          : (_progress.isAnimating ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: CpSpace.l),
                  IconButton(
                    tooltip: 'Next',
                    onPressed: _done ? null : _next,
                    icon: Icon(Icons.skip_next_rounded, color: onDark, size: 32),
                  ),
                ],
              ),
              const SizedBox(height: CpSpace.s),
              Text(
                'Captions on · Tap the left or right side to move',
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(color: onDark.withValues(alpha: 0.75)),
              ),
              const SizedBox(height: CpSpace.l),
            ],
          ),
        ),
      ),
    );
  }
}

class _EndCard extends StatelessWidget {
  const _EndCard({required this.onReplay, this.onLearnMore});
  final VoidCallback onReplay;
  final VoidCallback? onLearnMore;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_outline, size: 56, color: cp.paper),
        const SizedBox(height: CpSpace.m),
        Text('Nice, you learnt something new.',
            style: context.text.headlineSmall?.copyWith(color: cp.paper), textAlign: TextAlign.center),
        const SizedBox(height: CpSpace.xl),
        if (onLearnMore != null)
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cp.paper, foregroundColor: cp.navy),
            onPressed: onLearnMore,
            child: const Text('Learn more on this topic'),
          ),
        const SizedBox(height: CpSpace.s),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: cp.paper),
          onPressed: onReplay,
          child: const Text('Watch again'),
        ),
      ],
    );
  }
}
