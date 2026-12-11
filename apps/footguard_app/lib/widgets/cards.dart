import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'motion.dart';

export 'motion.dart' show PopIn, Pressable;

/// Solid card colours from the site. `dark` is the neutral surface card.
enum CardTone { dark, violet, alert, mint, blue }

/// Colours for a solid card tone: (background, ink, secondary ink, border).
(Color, Color, Color, Color?) cardColors(BuildContext context, CardTone tone) {
  final fg = context.fg;
  switch (tone) {
    case CardTone.dark:
      return (fg.surface, fg.text, fg.muted, fg.line);
    case CardTone.violet:
      return (Tok.plum, Tok.onCard, Tok.onCard2, null);
    case CardTone.alert:
      return (Tok.red, Tok.onCard, Tok.onCard2, null);
    case CardTone.mint:
      return (Tok.green, Tok.onCard, Tok.onCard2, null);
    case CardTone.blue:
      return (Tok.cobalt, Tok.onCard, Tok.onCard2, null);
  }
}

/// "Message card": mono caps header (FROM ... / time) and a readable body. Staggered reveal on first build.
class MessageCard extends StatelessWidget {
  const MessageCard({
    super.key,
    required this.from,
    this.time,
    this.title,
    required this.body,
    this.tone = CardTone.dark,
    this.footer,
    this.trailing,
    this.onTap,
    this.delayMs = 0,
  });

  final String from;
  final String? time;
  final String? title;
  final String body;
  final CardTone tone;
  final Widget? footer;
  final Widget? trailing;
  final VoidCallback? onTap;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final (bg, ink, sub, border) = cardColors(context, tone);
    return PopIn(
      delayMs: delayMs,
      child: Pressable(
        enabled: onTap != null,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(Tok.rCard),
            child: Ink(
              decoration: BoxDecoration(
                  color: bg, borderRadius: BorderRadius.circular(Tok.rCard), border: border == null ? null : Border.all(color: border)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(from.toUpperCase(),
                              style: T.mono(11.5, color: sub), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        if (time != null) Text(time!.toUpperCase(), style: T.mono(11.5, color: sub)),
                        if (trailing != null) ...[const SizedBox(width: 4), trailing!],
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (title != null) ...[
                      Text(title!, style: T.serif(27, color: ink)),
                      const SizedBox(height: 8),
                    ],
                    Text(body, style: T.body(17.5, color: ink)),
                    if (footer != null) ...[const SizedBox(height: 14), footer!],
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

/// Plain surface card.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.color, this.onTap});

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Pressable(
      enabled: onTap != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Tok.rCard),
          child: Ink(
            decoration: BoxDecoration(
              color: color ?? fg.surface,
              borderRadius: BorderRadius.circular(Tok.rCard),
              border: Border.all(color: fg.line),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Mono caps eyebrow with a short rule, e.g. `-- FOR YOU TODAY`.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Padding(
      padding: const EdgeInsets.only(top: 34, bottom: 14),
      child: LayoutBuilder(
          builder: (context, c) => Row(
                children: [
                  Container(width: 22, height: 1, color: fg.accent),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: math.max(80, c.maxWidth - (trailing != null ? 150 : 52))),
                    child: Text(text.toUpperCase(),
                        style: T.mono(12, color: fg.accent), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Container(height: 1, color: fg.line)),
                  if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                ],
              )),
    );
  }
}
