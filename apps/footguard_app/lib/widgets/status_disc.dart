import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'motion.dart';

/// Solid status-coloured disc (replaces the old thermal ring). Text inside is bone on the card colour.
class StatusDisc extends StatelessWidget {
  const StatusDisc({super.key, this.size = 200, this.status, this.child, this.color});

  final double size;
  final String? status;
  final Widget? child;

  /// Overrides the status colour (e.g. cobalt while loading).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? Tok.statusCard(status);
    final fg = context.fg;
    final reduce = reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? 1 : 0.92, end: 1),
      duration: reduce ? Duration.zero : Tok.reveal,
      curve: Tok.easeSoft,
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
      child: SizedBox.square(
        dimension: size,
        child: Stack(alignment: Alignment.center, children: [
          Container(
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: fg.line, width: 1.5)),
          ),
          Padding(
            padding: EdgeInsets.all(size * 0.045),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              curve: Tok.easeSoft,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              alignment: Alignment.center,
              child: DefaultTextStyle.merge(style: const TextStyle(color: Tok.onCard), child: child ?? const SizedBox()),
            ),
          ),
        ]),
      ),
    );
  }
}
