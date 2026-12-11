import 'package:flutter/material.dart';

import '../theme/tokens.dart';

bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Route transition: short fade + small rise (site easing). Skipped when animations are disabled.
class FgPageTransitionsBuilder extends PageTransitionsBuilder {
  const FgPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (reduceMotion(context)) return child;
    final curved = CurvedAnimation(parent: animation, curve: Tok.easeSoft, reverseCurve: Curves.easeIn);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.035), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

/// Fade + rise on first build (staggered with `delayMs`). Shows instantly when animations are disabled.
class PopIn extends StatefulWidget {
  const PopIn({super.key, required this.child, this.delayMs = 0});

  final Widget child;
  final int delayMs;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Tok.reveal);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
      return;
    }
    Future.delayed(Duration(milliseconds: widget.delayMs.clamp(0, 900)), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Tok.easeSoft);
    return AnimatedBuilder(
      animation: a,
      builder: (context, child) => Opacity(
        opacity: a.value.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, 18 * (1 - a.value)), child: child),
      ),
      child: widget.child,
    );
  }
}

/// Hover lift + press scale for anything tappable (listens without joining the gesture arena).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.enabled = true, this.lift = 3, this.pressScale = 0.975});

  final Widget child;
  final bool enabled;
  final double lift;
  final double pressScale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hover = false, _down = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || reduceMotion(context)) return widget.child;
    final dy = _down ? 0.0 : (_hover ? -widget.lift : 0.0);
    final s = _down ? widget.pressScale : 1.0;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() {
        _hover = false;
        _down = false;
      }),
      child: Listener(
        onPointerDown: (_) => setState(() => _down = true),
        onPointerUp: (_) => setState(() => _down = false),
        onPointerCancel: (_) => setState(() => _down = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Tok.easeSoft,
          transformAlignment: Alignment.center,
          transform: Matrix4.translationValues(0, dy, 0)..multiply(Matrix4.diagonal3Values(s, s, 1)),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Replays a short fade + rise whenever [index] changes (tab switches inside an IndexedStack).
class TabFade extends StatefulWidget {
  const TabFade({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<TabFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);

  @override
  void didUpdateWidget(TabFade old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !reduceMotion(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Tok.easeSoft);
    return AnimatedBuilder(
      animation: a,
      builder: (context, child) => Opacity(
        opacity: a.value.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, 14 * (1 - a.value)), child: child),
      ),
      child: widget.child,
    );
  }
}
