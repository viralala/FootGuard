import 'dart:io';

import 'package:flutter/material.dart';

import 'data.dart';
import 'strings.dart';
import 'theme.dart';

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.color = Colors.white, this.padding = const EdgeInsets.all(22)});
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

class FlagDot extends StatelessWidget {
  const FlagDot(this.flag, {super.key, this.size = 48});
  final Flag flag;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: t(flag.key),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: flag.color, shape: BoxShape.circle),
          child: Icon(flag.icon, color: Colors.white, size: size * 0.55),
        ),
      );
}

/// A square scan photo, with a box where the model looked.
class ScanPhoto extends StatelessWidget {
  const ScanPhoto(this.report, {super.key});
  final Report report;

  @override
  Widget build(BuildContext context) {
    final path = report.image!;
    final box = report.box;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(builder: (context, size) {
          final side = size.maxWidth;
          return Stack(fit: StackFit.expand, children: [
            path.startsWith('assets/')
                ? Image.asset(path, fit: BoxFit.cover)
                : Image.file(File(path), fit: BoxFit.cover, errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black12)),
            if (box != null)
              Positioned(
                left: box[0] * side,
                top: box[1] * side,
                width: box[2] * side,
                height: box[2] * side,
                child: DecoratedBox(
                  decoration: BoxDecoration(border: Border.all(color: report.flag.color, width: 4), borderRadius: BorderRadius.circular(18)),
                ),
              ),
          ]);
        }),
      ),
    );
  }
}

class ReportRow extends StatelessWidget {
  const ReportRow(this.report, {super.key, required this.onTap, this.showName = false});
  final Report report;
  final VoidCallback onTap;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final status = report.reply != null
        ? '${t('doctor')}: ${t(report.reply!)}'
        : report.sent
            ? t('waiting')
            : ago(report.time);
    return Panel(
      onTap: onTap,
      child: Row(children: [
        FlagDot(report.flag),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(showName ? report.patient : t(report.flag.key), style: big.copyWith(fontSize: 19)),
            const SizedBox(height: 2),
            Text(showName ? '${t(report.flag.key)} · ${ago(report.time)}' : status, style: muted),
          ]),
        ),
        if (showName && report.reply != null) const Icon(Icons.done_all_rounded, color: soft),
        const Icon(Icons.chevron_right_rounded, color: soft),
      ]),
    );
  }
}

String ago(DateTime time) {
  final d = DateTime.now().difference(time);
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  if (d.inHours < 24) return '${d.inHours} h';
  return '${d.inDays} d';
}
