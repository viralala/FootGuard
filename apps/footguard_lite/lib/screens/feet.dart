import 'package:flutter/material.dart';

import '../data.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';

/// Insole readings drawn on two feet. Numbers sit on the foot, no tables.
class FeetPage extends StatefulWidget {
  const FeetPage({super.key});

  @override
  State<FeetPage> createState() => _FeetPageState();
}

class _FeetPageState extends State<FeetPage> {
  var pressure = false;

  // Positions on a right-hand drawing of the left foot, 0..1.
  static const _tempAt = [Offset(.70, .10), Offset(.52, .31), Offset(.50, .86)];
  static const _pressureAt = [Offset(.70, .10), Offset(.70, .30), Offset(.48, .31), Offset(.27, .35), Offset(.40, .60), Offset(.50, .86)];

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(gap),
        children: [
          Text(t('feet'), style: title),
          const SizedBox(height: 24),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(minimumSize: const Size.fromHeight(52), textStyle: const TextStyle(fontFamily: 'Geist', fontSize: 16, fontWeight: FontWeight.w600)),
            segments: [ButtonSegment(value: false, label: Text('${t('warm')} °C')), ButtonSegment(value: true, label: Text('${t('press')} kPa'))],
            selected: {pressure},
            onSelectionChanged: (s) => setState(() => pressure = s.first),
          ),
          const SizedBox(height: 28),
          Row(children: [
            Expanded(child: _foot(t('left'), true)),
            const SizedBox(width: 20),
            Expanded(child: _foot(t('right'), false)),
          ]),
          const SizedBox(height: 28),
          if (!pressure && heatGap >= 2.2) ...[
            Panel(
              child: Row(children: [
                const Icon(Icons.thermostat_rounded, color: amber, size: 34),
                const SizedBox(width: 16),
                Expanded(child: Text(t('heat'), style: body)),
              ]),
            ),
            const SizedBox(height: 16),
          ],
          Row(children: [
            Expanded(child: _stat(t('sugar'), '$sugar', 'mg/dL')),
            const SizedBox(width: 16),
            Expanded(child: _stat(t('steps'), '$steps', '')),
          ]),
          const SizedBox(height: 20),
          Text(t('demo'), style: muted, textAlign: TextAlign.center),
        ],
      );

  Widget _stat(String name, String value, String unit) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: muted),
          const SizedBox(height: 6),
          Text(value, style: title.copyWith(fontSize: 28)),
          Text(unit, style: muted),
        ]),
      );

  Widget _foot(String name, bool isLeft) {
    final values = pressure ? (isLeft ? leftPressure : rightPressure) : (isLeft ? leftTemp : rightTemp);
    final spots = pressure ? _pressureAt : _tempAt;

    Color colour(int i) {
      if (pressure) return values[i] >= 250 ? red : (values[i] >= 200 ? amber : green);
      final d = values[i] - (isLeft ? rightTemp : leftTemp)[i];
      return d >= 2.2 ? red : green;
    }

    return Column(children: [
      AspectRatio(
        aspectRatio: .46,
        child: LayoutBuilder(builder: (context, size) {
          return Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: CustomPaint(painter: _FootPainter(mirror: !isLeft))),
            for (var i = 0; i < values.length; i++)
              Positioned(
                left: (isLeft ? spots[i].dx : 1 - spots[i].dx) * size.maxWidth - 23,
                top: spots[i].dy * size.maxHeight - 18,
                width: 46,
                height: 36,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: colour(i), borderRadius: BorderRadius.circular(18)),
                  child: Text(
                    pressure ? '${values[i]}' : values[i].toStringAsFixed(1),
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ]);
        }),
      ),
      const SizedBox(height: 12),
      Text(name, style: big.copyWith(fontSize: 17)),
    ]);
  }
}

class _FootPainter extends CustomPainter {
  const _FootPainter({required this.mirror});
  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (mirror) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    final sole = Path()
      ..moveTo(.12 * w, .30 * h)
      ..cubicTo(.14 * w, .19 * h, .55 * w, .14 * h, .82 * w, .19 * h)
      ..cubicTo(.98 * w, .24 * h, .94 * w, .38 * h, .76 * w, .50 * h)
      ..cubicTo(.64 * w, .60 * h, .74 * w, .70 * h, .80 * w, .82 * h)
      ..cubicTo(.86 * w, .96 * h, .68 * w, h, .50 * w, h)
      ..cubicTo(.28 * w, h, .16 * w, .94 * h, .18 * w, .82 * h)
      ..cubicTo(.22 * w, .62 * h, .08 * w, .46 * h, .12 * w, .30 * h)
      ..close();
    final fill = Paint()..color = Colors.white;
    canvas.drawPath(sole, fill);
    const toes = [(.72, .09, .15), (.50, .09, .085), (.35, .12, .075), (.22, .16, .07), (.12, .21, .065)];
    for (final (x, y, r) in toes) {
      canvas.drawCircle(Offset(x * w, y * h), r * w, fill);
    }
  }

  @override
  bool shouldRepaint(_FootPainter old) => old.mirror != mirror;
}
