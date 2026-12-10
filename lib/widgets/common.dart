import 'package:flutter/material.dart';

import '../data/helplines.dart';
import '../models/content.dart';
import '../services/launcher.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Rounded surface card with a Pebble border and a soft shadow.
class CpCard extends StatelessWidget {
  const CpCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.borderColor,
    this.padding = const EdgeInsets.all(CpSpace.l),
    this.radius = CpRadius.card,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? cp.border),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(color: cp.navy.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Material(
        color: color ?? cp.paper,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.background, this.foreground, this.icon});

  final String label;
  final Color? background;
  final Color? foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final fg = foreground ?? cp.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background ?? cp.blueSoft, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
          Flexible(
            child: Text(label, style: context.text.labelSmall?.copyWith(color: fg), overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

class SeverityPill extends StatelessWidget {
  const SeverityPill(this.severity, {super.key});
  final Severity severity;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return switch (severity) {
      Severity.urgent =>
        Pill(severity.label, background: cp.warmSoft, foreground: cp.warm, icon: Icons.priority_high_rounded),
      Severity.important => Pill(severity.label, background: cp.sparkSoft, foreground: cp.sparkText),
      Severity.info => Pill(severity.label, background: cp.blueSoft, foreground: cp.muted),
    };
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.subtitle, this.actionLabel, this.onAction});

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: CpSpace.xxl, bottom: CpSpace.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(title, style: context.text.titleLarge)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: context.text.bodySmall),
                ],
              ],
            ),
          ),
          if (actionLabel != null) TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class IconBubble extends StatelessWidget {
  const IconBubble(this.icon, {super.key, this.size = 44, this.background, this.foreground});

  final IconData icon;
  final double size;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background ?? cp.blueSoft, borderRadius: BorderRadius.circular(size * 0.32)),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.5, color: foreground ?? cp.navy),
    );
  }
}

/// The Cyber Potter mark: a shield on Potter Navy with a Logo Spark dot.
class CpLogo extends StatelessWidget {
  const CpLogo({super.key, this.size = 72});
  final double size;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Semantics(
      label: 'Cyber Potter logo',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: cp.navy, borderRadius: BorderRadius.circular(size * 0.28)),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.shield_outlined, size: size * 0.56, color: cp.paper),
            Positioned(
              right: size * 0.2,
              top: size * 0.18,
              child: Container(
                width: size * 0.14,
                height: size * 0.14,
                decoration: BoxDecoration(color: cp.spark, shape: BoxShape.circle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum BannerTone { info, caution, success }

class InfoBanner extends StatelessWidget {
  const InfoBanner(this.text, {super.key, this.icon, this.tone = BannerTone.info, this.title});

  final String text;
  final String? title;
  final IconData? icon;
  final BannerTone tone;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    final (bg, fg, defaultIcon) = switch (tone) {
      BannerTone.info => (cp.blueSoft, cp.navy, Icons.info_outline),
      BannerTone.caution => (cp.warmSoft, cp.warm, Icons.warning_amber_rounded),
      BannerTone.success => (cp.successSoft, cp.success, Icons.check_circle_outline),
    };
    return Container(
      padding: const EdgeInsets.all(CpSpace.m + 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? defaultIcon, size: 20, color: fg),
          const SizedBox(width: CpSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(title!, style: context.text.titleSmall?.copyWith(color: cp.navy)),
                  const SizedBox(height: 2),
                ],
                Text(text, style: context.text.bodyMedium?.copyWith(color: cp.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.icon, required this.title, required this.message, this.actions = const []});

  final IconData icon;
  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CpSpace.xxl, vertical: CpSpace.x3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconBubble(icon, size: 64),
          const SizedBox(height: CpSpace.l),
          Text(title, style: context.text.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: CpSpace.s),
          Text(message, style: context.text.bodyMedium?.copyWith(color: context.cp.muted), textAlign: TextAlign.center),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: CpSpace.xl),
            for (final a in actions)
              Padding(
                  padding: const EdgeInsets.only(bottom: CpSpace.s), child: SizedBox(width: double.infinity, child: a)),
          ],
        ],
      ),
    );
  }
}

/// A selectable row used in setup, settings and sheets.
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.description,
    this.leading,
  });

  final String label;
  final String? description;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? cp.sparkSoft : cp.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? cp.spark : cp.border, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: CpSpace.m),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: CpSpace.m)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label, style: context.text.titleSmall?.copyWith(color: cp.navy)),
                        if (description != null) ...[
                          const SizedBox(height: 2),
                          Text(description!, style: context.text.bodySmall),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: CpSpace.s),
                  Icon(
                    selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                    color: selected ? cp.sparkText : cp.border,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill-shaped toggle for compact choices.
class SelectPill extends StatelessWidget {
  const SelectPill({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? cp.navy : cp.paper,
        shape: StadiumBorder(side: BorderSide(color: selected ? cp.navy : cp.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: selected ? cp.paper : cp.navy),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: context.text.labelMedium?.copyWith(color: selected ? cp.paper : cp.navy),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AvatarCircle extends StatelessWidget {
  const AvatarCircle({super.key, required this.emoji, required this.colorIndex, this.size = 44});

  final String emoji;
  final int colorIndex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bg = CpColors.avatarBackgrounds[colorIndex % CpColors.avatarBackgrounds.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: Border.all(color: context.cp.border)),
      alignment: Alignment.center,
      child: Text(emoji, style: TextStyle(fontSize: size * 0.5), textScaler: TextScaler.noScaling),
    );
  }
}

/// Calm, prominent route to the 1930 helpline for money-related cases.
class EmergencyCallCard extends StatelessWidget {
  const EmergencyCallCard({super.key, this.title, this.message});

  final String? title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return CpCard(
      color: cp.warmSoft,
      borderColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(Icons.phone_in_talk_outlined, size: 40, background: cp.paper, foreground: cp.warm),
              const SizedBox(width: CpSpace.m),
              Expanded(child: Text(title ?? 'Lost money to a scam?', style: context.text.titleLarge)),
            ],
          ),
          const SizedBox(height: CpSpace.s),
          Text(
            message ?? 'Call 1930, the National Cyber Crime Helpline, as soon as you can. The first hours matter most.',
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: CpSpace.m),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Launcher.call(context, helpline1930.value),
              icon: const Icon(Icons.call),
              label: const Text('Call 1930'),
            ),
          ),
        ],
      ),
    );
  }
}

class HelplineCard extends StatelessWidget {
  const HelplineCard(this.helpline, {super.key});
  final Helpline helpline;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    void act() => helpline.isPhone ? Launcher.call(context, helpline.value) : Launcher.open(context, helpline.value);
    return CpCard(
      onTap: act,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(helpline.icon, size: 40),
          const SizedBox(width: CpSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(helpline.name, style: context.text.titleSmall?.copyWith(color: cp.navy)),
                const SizedBox(height: 2),
                Text(helpline.display, style: context.text.titleMedium?.copyWith(color: cp.sparkText)),
                const SizedBox(height: 4),
                Text(helpline.description, style: context.text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: CpSpace.s),
          Icon(helpline.isPhone ? Icons.call : Icons.open_in_new, color: cp.navy, semanticLabel: helpline.actionLabel),
        ],
      ),
    );
  }
}

InputDecoration cpInput(BuildContext context, {String? hint, String? label, String? errorText, Widget? prefixIcon}) {
  final cp = context.cp;
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(CpRadius.input), borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    labelText: label,
    errorText: errorText,
    errorMaxLines: 3,
    prefixIcon: prefixIcon,
    filled: true,
    fillColor: cp.paper,
    hintStyle: TextStyle(color: cp.muted),
    contentPadding: const EdgeInsets.symmetric(horizontal: CpSpace.l, vertical: 14),
    border: border(cp.border),
    enabledBorder: border(cp.border),
    focusedBorder: border(cp.spark, 2),
    errorBorder: border(cp.warm),
    focusedErrorBorder: border(cp.warm, 2),
  );
}

/// "Updated 3 days ago"
String timeAgo(DateTime date, [DateTime? now]) {
  final diff = (now ?? DateTime.now()).difference(date);
  if (diff.inMinutes < 60) return 'just now';
  if (diff.inHours < 24) return 'today';
  if (diff.inDays == 1) return 'yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  final weeks = diff.inDays ~/ 7;
  if (weeks < 5) return weeks == 1 ? '1 week ago' : '$weeks weeks ago';
  final months = diff.inDays ~/ 30;
  return months <= 1 ? '1 month ago' : '$months months ago';
}

IconData iconForType(ContentType type) => switch (type) {
      ContentType.alert => Icons.campaign_outlined,
      ContentType.tip => Icons.lightbulb_outline,
      ContentType.short => Icons.smart_display_outlined,
      ContentType.article => Icons.auto_stories_outlined,
      ContentType.guide => Icons.fact_check_outlined,
    };

/// A form label with a "Required" tag, read out as "Your name, required".
class RequiredLabel extends StatelessWidget {
  const RequiredLabel(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final cp = context.cp;
    return Semantics(
      label: '$label, required',
      excludeSemantics: true,
      child: Text.rich(TextSpan(
        text: label,
        style: context.text.titleSmall?.copyWith(color: cp.navy),
        children: [
          TextSpan(
            text: '  Required',
            style: context.text.labelSmall?.copyWith(color: cp.warm, fontWeight: FontWeight.w600),
          ),
        ],
      )),
    );
  }
}
