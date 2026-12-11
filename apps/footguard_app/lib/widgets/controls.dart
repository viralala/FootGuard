import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'motion.dart';

enum BigTone { primary, secondary, danger, mint }

/// Big touch target (>= 56 px), icon always with words.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.tone = BigTone.secondary,
    this.height = 60,
    this.busy = false,
    this.expand = true,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final BigTone tone;
  final double height;
  final bool busy;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    late Color bg, ink;
    BorderSide side = BorderSide.none;
    switch (tone) {
      case BigTone.primary:
        bg = fg.text;
        ink = fg.ink;
      case BigTone.secondary:
        bg = Colors.transparent;
        ink = fg.text;
        side = BorderSide(color: fg.isDark ? const Color(0x42FBF8F3) : const Color(0x47191919), width: 1.2);
      case BigTone.danger:
        bg = Tok.red;
        ink = Tok.onCard;
      case BigTone.mint:
        bg = Tok.green;
        ink = Tok.onCard;
    }
    final disabled = onPressed == null || busy;
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: ink))
        else if (icon != null)
          Icon(icon, size: 22, color: ink),
        if (icon != null || busy) const SizedBox(width: 10),
        Flexible(
          child: Text(label,
              style: T.body(17, color: ink, weight: FontWeight.w600, height: 1.15),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
    return Opacity(
      opacity: disabled && !busy ? 0.5 : 1,
      child: Pressable(
        enabled: !disabled,
        lift: 2,
        pressScale: 0.97,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(56, height)),
          child: Material(
            color: bg,
            shape: StadiumBorder(side: side),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: disabled ? null : onPressed,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14), child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented "story" progress bar for multi-step flows.
class StoryProgress extends StatelessWidget {
  const StoryProgress({super.key, required this.count, required this.index, this.color});

  final int count;
  final int index;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final on = color ?? fg.text;
    return Row(
      children: List.generate(count, (i) {
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i == count - 1 ? 0 : 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 4,
                child: Stack(children: [
                  Container(color: fg.line),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: i < index ? 1 : (i == index ? 0.5 : 0)),
                    duration: const Duration(milliseconds: 500),
                    curve: Tok.easeStrong,
                    builder: (context, v, _) => FractionallySizedBox(widthFactor: v, child: Container(color: on)),
                  ),
                ]),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class PillNavItem {
  const PillNavItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

/// Floating bottom-centre pill navigation; active tab inverted.
class PillNav extends StatelessWidget {
  const PillNav({super.key, required this.items, required this.index, required this.onTap});

  final List<PillNavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Center(
        heightFactor: 1,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: fg.isDark ? 0.5 : 0.12), blurRadius: 28, offset: const Offset(0, 8))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: fg.ink.withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: fg.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < items.length; i++)
                Flexible(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: items[i].label,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTap(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Tok.easeStrong,
                        constraints: const BoxConstraints(minHeight: 56, minWidth: 60),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: i == index ? fg.text : Colors.transparent,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(items[i].icon, size: 22, color: i == index ? fg.ink : fg.muted),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(items[i].label.toUpperCase(),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: T.mono(10, color: i == index ? fg.ink : fg.muted, spacing: 0.02)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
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

/// One shared TTS engine.
class Speaker {
  Speaker._();
  static final FlutterTts _tts = FlutterTts();
  static final ValueNotifier<bool> speaking = ValueNotifier(false);
  static bool _init = false;

  /// Locale for a UI language. Marathi (mr-IN) falls back to Hindi (hi-IN), then English, when the
  /// browser / OS has no Marathi voice.
  static Future<String> _pickLocale(String lang) async {
    final wanted = switch (lang) { 'hi' => ['hi-IN'], 'mr' => ['mr-IN', 'hi-IN'], _ => ['en-IN'] };
    for (final l in wanted) {
      try {
        final ok = await _tts.isLanguageAvailable(l);
        if (ok == true || ok == 1) return l;
      } catch (_) {/* engine cannot tell: try the next one */}
    }
    return wanted.length == 1 ? wanted.first : (wanted.last);
  }

  static Future<void> say(String text, String lang) async {
    try {
      if (!_init) {
        _init = true;
        _tts.setCompletionHandler(() => speaking.value = false);
        _tts.setCancelHandler(() => speaking.value = false);
        _tts.setErrorHandler((_) => speaking.value = false);
      }
      await _tts.stop();
      await _tts.setLanguage(await _pickLocale(lang));
      await _tts.setSpeechRate(0.9);
      speaking.value = true;
      await _tts.speak(text);
    } catch (_) {
      speaking.value = false;
    }
  }

  static Future<void> stop() async {
    speaking.value = false;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// Read-aloud button. `summary` builds the text at tap time so it reflects the current screen.
class SpeakButton extends StatelessWidget {
  const SpeakButton({super.key, required this.summary, this.compact = true});

  final String Function() summary;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return ValueListenableBuilder<bool>(
      valueListenable: Speaker.speaking,
      builder: (context, speaking, _) {
        void onTap() => speaking ? Speaker.stop() : Speaker.say(summary(), app.lang);
        final icon = speaking ? Icons.stop_circle_outlined : Icons.volume_up_rounded;
        final label = speaking ? app.t('common.stop') : app.t('common.read_aloud');
        if (compact) {
          return Tooltip(
            message: label,
            child: InkResponse(
              onTap: onTap,
              radius: 28,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: speaking ? fg.ok : fg.line),
                  color: speaking ? fg.ok.withValues(alpha: 0.12) : Colors.transparent,
                ),
                child: Icon(icon, color: speaking ? fg.ok : fg.text, size: 22, semanticLabel: label),
              ),
            ),
          );
        }
        return TextButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 20),
          label: Text(label, style: T.body(16, weight: FontWeight.w700)),
          style: TextButton.styleFrom(foregroundColor: fg.text, minimumSize: const Size(48, 44)),
        );
      },
    );
  }
}

/// Circular progress ring (checklist, timers).
class ProgressRing extends StatelessWidget {
  const ProgressRing(
      {super.key, required this.value, this.size = 96, this.stroke = 8, this.color, this.child});

  final double value;
  final double size;
  final double stroke;
  final Color? color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 900),
        curve: Tok.easeStrong,
        builder: (context, v, _) => CustomPaint(
          painter: _RingProgressPainter(v, stroke, fg.line, color, fg.accent),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingProgressPainter extends CustomPainter {
  _RingProgressPainter(this.v, this.stroke, this.track, this.color, this.accent);
  final double v, stroke;
  final Color track, accent;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(r, 0, math.pi * 2, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = track);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    if (color != null) {
      p.color = color!;
    } else {
      p.color = accent;
    }
    if (v > 0) canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p);
  }

  @override
  bool shouldRepaint(_RingProgressPainter old) => old.v != v || old.track != track || old.color != color || old.accent != accent;
}
