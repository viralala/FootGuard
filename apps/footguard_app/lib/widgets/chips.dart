import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Status pill in the status colour.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.large = false});

  final String? status;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = Tok.status(status);
    final label = status == null ? '—' : app.t('status.$status');
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 14 : 10, vertical: large ? 8 : 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(Tok.rPill),
        border: Border.all(color: c.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(label.toUpperCase(),
                style: T.mono(large ? 13 : 11.5, color: statusInk(context, status)),
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

/// LIVE / SIMULATED / MIXED tag. Every reading carries one.
class SourceTag extends StatefulWidget {
  const SourceTag(this.source, {super.key});

  final String? source;

  @override
  State<SourceTag> createState() => _SourceTagState();
}

class _SourceTagState extends State<SourceTag> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void initState() {
    super.initState();
    if (widget.source == 'live') _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(SourceTag old) {
    super.didUpdateWidget(old);
    if (widget.source == 'live' && !_c.isAnimating) _c.repeat(reverse: true);
    if (widget.source != 'live') _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final s = widget.source ?? 'simulated';
    final live = s == 'live';
    final mixed = s == 'mixed';
    final color = live ? fg.ok : (mixed ? fg.warn : fg.muted);
    final label = live ? app.t('common.live') : (mixed ? app.t('common.mixed') : app.t('common.simulated'));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Tok.rPill),
        border: Border.all(color: color.withValues(alpha: 0.8)),
        color: live ? fg.ok.withValues(alpha: 0.12) : Colors.transparent,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        FadeTransition(
          opacity: live ? Tween(begin: 0.3, end: 1.0).animate(_c) : const AlwaysStoppedAnimation(1),
          child: Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 6),
        Text(label.toUpperCase(), style: T.mono(10.5, color: color)),
      ]),
    );
  }
}

/// The ribbon that is always on screen.
class DemoRibbon extends StatelessWidget {
  const DemoRibbon({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Material(
      color: Tok.plum,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 26,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(app.t('common.demo_ribbon').toUpperCase(),
                  style: T.mono(10.5, color: Tok.onCard, spacing: 0.1), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
      ),
    );
  }
}

/// Language picker pill (English / हिंदी / मराठी). Opens a small menu; used wherever the old EN/हिं toggle was.
class LangPicker extends StatelessWidget {
  const LangPicker({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final cur = AppState.languages.firstWhere((l) => l.code == app.lang, orElse: () => AppState.languages.first);
    return Semantics(
      button: true,
      label: '${app.t('common.language')}: ${cur.name}',
      child: PopupMenuButton<String>(
        tooltip: app.t('common.language'),
        offset: const Offset(0, 46),
        onSelected: app.setLang,
        itemBuilder: (context) => [
          for (final l in AppState.languages)
            PopupMenuItem<String>(
              value: l.code,
              height: 48,
              child: Row(children: [
                SizedBox(width: 22, child: l.code == app.lang ? Icon(Icons.check_rounded, size: 18, color: fg.accent) : null),
                const SizedBox(width: 6),
                Text(l.name, style: T.body(16, weight: l.code == app.lang ? FontWeight.w600 : FontWeight.w400)),
              ]),
            ),
        ],
        child: Container(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
          decoration: BoxDecoration(border: Border.all(color: fg.line), borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.translate_rounded, size: 17, color: fg.text),
            const SizedBox(width: 7),
            Text(cur.short, style: T.mono(12.5, color: fg.text, spacing: 0.04)),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 18, color: fg.muted),
          ]),
        ),
      ),
    );
  }
}

/// Sun / moon button that flips the persisted light / dark theme.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final dark = fg.isDark;
    return Semantics(
      button: true,
      label: app.t('settings.theme'),
      child: Tooltip(
        message: app.t('settings.theme'),
        child: InkResponse(
          onTap: () => app.setTheme(dark ? ThemeMode.light : ThemeMode.dark),
          radius: 26,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: fg.line)),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (c, a) => RotationTransition(
                  turns: Tween(begin: 0.85, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: c)),
              child: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  key: ValueKey(dark), size: 20, color: fg.text),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small mono label/value used across data tiles.
class MonoLabel extends StatelessWidget {
  const MonoLabel(this.text, {super.key, this.color, this.size = 11.5});

  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: T.mono(size, color: color == null ? context.fg.muted : legible(context, color!)));
}
