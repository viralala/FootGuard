import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';

/// Sensor layout, copied from backend/app/sensors.py (single source of truth there).
/// x, y in a 0..1 box of a RIGHT foot seen from above, toes at y = 0. Mirror x for the left foot.
const pressureSites = ['hallux', 'met1', 'met3', 'met5', 'midfoot', 'heel'];
const tempSites = ['hallux', 'met1', 'heel'];
const sitePositions = <String, Offset>{
  'hallux': Offset(0.30, 0.10),
  'met1': Offset(0.28, 0.30),
  'met3': Offset(0.50, 0.30),
  'met5': Offset(0.72, 0.36),
  'midfoot': Offset(0.62, 0.60),
  'heel': Offset(0.48, 0.88),
};

/// Toe centres for the touch test drawing (right foot; mirror for left).
const toePositions = <String, Offset>{
  'hallux': Offset(0.27, 0.10),
  'toe2': Offset(0.45, 0.085),
  'toe3': Offset(0.58, 0.10),
  'toe4': Offset(0.70, 0.135),
  'toe5': Offset(0.80, 0.18),
};
const _toeRadius = <String, double>{'hallux': 0.095, 'toe2': 0.058, 'toe3': 0.052, 'toe4': 0.047, 'toe5': 0.042};

Offset sitePos(String foot, Offset p) => foot == 'L' ? Offset(1 - p.dx, p.dy) : p;

/// Everything the map needs. Values may be null (no data).
class FootData {
  const FootData({
    this.pressure = const {},
    this.temp = const {},
    this.deltaT = const {},
    this.threshold = 2.2,
    this.hotFoot,
    this.hotSite,
  });

  /// pressure['L']['met1'] in kPa
  final Map<String, Map<String, double?>> pressure;

  /// temp['L']['hallux'] in °C
  final Map<String, Map<String, double?>> temp;

  /// ΔT (L − R) per temp site
  final Map<String, double?> deltaT;
  final double threshold;
  final String? hotFoot;
  final String? hotSite;

  bool get isEmpty =>
      pressure.values.every((m) => m.values.every((v) => v == null)) && deltaT.values.every((v) => v == null);

  /// Build from GET /api/me/foot.
  factory FootData.fromFootMap(Map<String, dynamic> m) {
    final feet = asM(m['feet']);
    final p = <String, Map<String, double?>>{};
    final t = <String, Map<String, double?>>{};
    for (final f in ['L', 'R']) {
      p[f] = {};
      t[f] = {};
      for (final s in asL(asM(feet[f])['sites'])) {
        p[f]![s['site'] as String] = asD(s['pressure_kpa']);
        if (tempSites.contains(s['site'])) t[f]![s['site'] as String] = asD(s['temp_c']);
      }
    }
    final dt = <String, double?>{for (final d in asL(m['delta_t'])) d['site'] as String: asD(d['delta_t_c'])};
    final hot = asM(m['hottest']);
    return FootData(
      pressure: p,
      temp: t,
      deltaT: dt,
      threshold: asD(m['delta_t_threshold_c']) ?? 2.2,
      hotFoot: hot['foot'] as String?,
      hotSite: hot['site'] as String?,
    );
  }

  /// Build from GET /api/demo/live/{id} (one instantaneous frame per shoe).
  factory FootData.fromLive(Map<String, dynamic> m, {double threshold = 2.2}) {
    final shoes = asM(m['shoes']);
    final p = <String, Map<String, double?>>{};
    final t = <String, Map<String, double?>>{};
    for (final f in ['L', 'R']) {
      final s = asM(shoes[f]);
      p[f] = asM(s['pressure_kpa']).map((k, v) => MapEntry(k, asD(v)));
      t[f] = asM(s['temp_c']).map((k, v) => MapEntry(k, asD(v)));
    }
    final dt = <String, double?>{};
    String? hotFoot, hotSite;
    double best = 0;
    for (final s in tempSites) {
      final l = t['L']?[s], r = t['R']?[s];
      dt[s] = (l != null && r != null) ? double.parse((l - r).toStringAsFixed(2)) : null;
      if (dt[s] != null && dt[s]!.abs() > best) {
        best = dt[s]!.abs();
        hotSite = s;
        hotFoot = dt[s]! > 0 ? 'L' : 'R';
      }
    }
    return FootData(pressure: p, temp: t, deltaT: dt, threshold: threshold, hotFoot: hotFoot, hotSite: hotSite);
  }

  static double? _l(double? a, double? b, double t) {
    if (a == null) return b;
    if (b == null) return t < 1 ? a : null;
    return a + (b - a) * t;
  }

  static Map<String, double?> _lm(Map<String, double?>? a, Map<String, double?>? b, double t) {
    final keys = {...?a?.keys, ...?b?.keys};
    return {for (final k in keys) k: _l(a?[k], b?[k], t)};
  }

  static FootData lerp(FootData a, FootData b, double t) => FootData(
        pressure: {for (final f in ['L', 'R']) f: _lm(a.pressure[f], b.pressure[f], t)},
        temp: {for (final f in ['L', 'R']) f: _lm(a.temp[f], b.temp[f], t)},
        deltaT: _lm(a.deltaT, b.deltaT, t),
        threshold: b.threshold,
        hotFoot: b.hotFoot,
        hotSite: b.hotSite,
      );
}

class _FootDataTween extends Tween<FootData> {
  _FootDataTween({super.end});
  @override
  FootData lerp(double t) => FootData.lerp(begin ?? end!, end!, t);
}

/// Both feet seen from above (left foot on the left), 6 pressure sites sized and coloured by kPa
/// in the thermal palette, 3 temperature probes as rings, ΔT labels in the middle column.
class FootHeatMap extends StatefulWidget {
  const FootHeatMap({
    super.key,
    required this.data,
    this.scaleKpa = 450,
    this.leftLabel = 'LEFT',
    this.rightLabel = 'RIGHT',
    this.siteLabel,
  });

  final FootData data;
  final double scaleKpa;
  final String leftLabel, rightLabel;
  final String Function(String site)? siteLabel;

  @override
  State<FootHeatMap> createState() => _FootHeatMapState();
}

class _FootHeatMapState extends State<FootHeatMap> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return AspectRatio(
      aspectRatio: 1 / 1.0,
      child: TweenAnimationBuilder<FootData>(
        tween: _FootDataTween(end: widget.data),
        duration: const Duration(milliseconds: 900),
        curve: Tok.easeStrong,
        builder: (context, d, _) => AnimatedBuilder(
          animation: _pulse,
          builder: (context, _) => CustomPaint(
            painter: _HeatPainter(
              data: d,
              pulse: _pulse.value,
              scaleKpa: widget.scaleKpa,
              fg: fg,
              leftLabel: widget.leftLabel,
              rightLabel: widget.rightLabel,
            ),
          ),
        ),
      ),
    );
  }
}

/// Unit-box outline of a right foot sole (toes drawn separately).
Path footSolePath(Rect box, {required bool left}) {
  Offset p(double x, double y) => Offset(box.left + (left ? 1 - x : x) * box.width, box.top + y * box.height);
  final path = Path();
  final s = p(0.17, 0.24);
  path.moveTo(s.dx, s.dy);
  void c(double x1, double y1, double x2, double y2, double x3, double y3) {
    final a = p(x1, y1), b = p(x2, y2), e = p(x3, y3);
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, e.dx, e.dy);
  }

  c(0.30, 0.16, 0.70, 0.17, 0.86, 0.26);
  c(0.96, 0.33, 0.88, 0.52, 0.80, 0.64);
  c(0.74, 0.76, 0.80, 0.87, 0.70, 0.95);
  c(0.60, 1.02, 0.36, 1.01, 0.29, 0.92);
  c(0.23, 0.84, 0.34, 0.70, 0.36, 0.58);
  c(0.37, 0.47, 0.11, 0.44, 0.17, 0.24);
  path.close();
  return path;
}

void paintFootOutline(Canvas canvas, Rect box, {required bool left, required FgColors fg, Map<String, Color>? toeFill}) {
  final fill = Paint()..color = fg.isDark ? const Color(0xFF111111) : const Color(0xFFE8E1D5);
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..color = fg.muted.withValues(alpha: 0.7);
  final sole = footSolePath(box, left: left);
  canvas.drawPath(sole, fill);
  canvas.drawPath(sole, stroke);
  toePositions.forEach((k, o) {
    final c = Offset(box.left + (left ? 1 - o.dx : o.dx) * box.width, box.top + o.dy * box.height);
    final r = _toeRadius[k]! * box.width;
    final rect = Rect.fromCenter(center: c, width: r * 2, height: r * 2.3);
    canvas.drawOval(rect, Paint()..color = toeFill?[k] ?? fill.color);
    canvas.drawOval(rect, stroke);
  });
}

Offset toeCenter(Rect box, String toe, {required bool left}) {
  final o = toePositions[toe]!;
  return Offset(box.left + (left ? 1 - o.dx : o.dx) * box.width, box.top + o.dy * box.height);
}

double toeRadius(Rect box, String toe) => _toeRadius[toe]! * box.width;

/// Two foot boxes in a square canvas, with a middle column.
(Rect, Rect) footBoxes(Size size) {
  final w = size.width;
  final h = size.height;
  final bw = w * 0.38;
  final bh = h * 0.86;
  final top = h * 0.02;
  return (Rect.fromLTWH(w * 0.04, top, bw, bh), Rect.fromLTWH(w * 0.58, top, bw, bh));
}

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.data,
    required this.pulse,
    required this.scaleKpa,
    required this.fg,
    required this.leftLabel,
    required this.rightLabel,
  });

  final FootData data;
  final double pulse;
  final double scaleKpa;
  final FgColors fg;
  final String leftLabel, rightLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final (lb, rb) = footBoxes(size);
    for (final f in ['L', 'R']) {
      final box = f == 'L' ? lb : rb;
      paintFootOutline(canvas, box, left: f == 'L', fg: fg);
      canvas.save();
      canvas.clipPath(footSolePath(box, left: f == 'L').shift(Offset.zero)
        ..addOval(Rect.fromCircle(
            center: toeCenter(box, 'hallux', left: f == 'L'), radius: toeRadius(box, 'hallux') * 1.3)));
      // Pressure blobs
      for (final s in pressureSites) {
        final v = data.pressure[f]?[s];
        final o = sitePos(f, sitePositions[s]!);
        final c = Offset(box.left + o.dx * box.width, box.top + o.dy * box.height);
        if (v == null) {
          canvas.drawCircle(c, box.width * 0.03, Paint()..color = fg.muted.withValues(alpha: 0.35));
          continue;
        }
        final t = (v / scaleKpa).clamp(0.0, 1.0);
        final col = Tok.thermalAt(t);
        final r = box.width * (0.09 + 0.11 * t);
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = ui.Gradient.radial(c, r, [col.withValues(alpha: 0.95), col.withValues(alpha: 0.35), col.withValues(alpha: 0)],
                const [0, 0.55, 1]),
        );
      }
      canvas.restore();
      // Centre dots on top
      for (final s in pressureSites) {
        final v = data.pressure[f]?[s];
        if (v == null) continue;
        final o = sitePos(f, sitePositions[s]!);
        final c = Offset(box.left + o.dx * box.width, box.top + o.dy * box.height);
        canvas.drawCircle(c, 2.6, Paint()..color = Colors.white.withValues(alpha: 0.9));
      }
      // Temperature probes
      for (final s in tempSites) {
        final o = sitePos(f, sitePositions[s]!);
        final c = Offset(box.left + o.dx * box.width, box.top + o.dy * box.height);
        final temp = data.temp[f]?[s];
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = temp == null ? fg.muted.withValues(alpha: 0.5) : Tok.thermalAt(((temp - 28) / 8).clamp(0, 1));
        canvas.drawCircle(c, box.width * 0.075, ring);
        final isHot = data.hotFoot == f && data.hotSite == s && (data.deltaT[s]?.abs() ?? 0) > data.threshold;
        if (isHot) {
          final pr = box.width * (0.08 + 0.12 * pulse);
          canvas.drawCircle(
              c,
              pr,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..color = Tok.alert.withValues(alpha: (1 - pulse).clamp(0, 1)));
        }
        if (temp != null) {
          _text(canvas, '${temp.toStringAsFixed(1)}°', c + Offset(0, box.width * 0.075 + 9), 10, fg.text,
              bg: fg.ink.withValues(alpha: 0.7));
        }
      }
      // Foot label
      _text(canvas, f == 'L' ? leftLabel : rightLabel, Offset(box.center.dx, box.bottom + 16), 11, fg.muted);
    }

    // ΔT column
    final midX = size.width / 2;
    _text(canvas, 'ΔT L−R', Offset(midX, lb.top + 6), 9.5, fg.muted);
    for (final s in tempSites) {
      final y = lb.top + sitePositions[s]!.dy * lb.height;
      final v = data.deltaT[s];
      final over = v != null && v.abs() > data.threshold;
      if (over) {
        final dash = Paint()
          ..color = Tok.alert.withValues(alpha: 0.7)
          ..strokeWidth = 1.2;
        final lx = lb.left + sitePos('L', sitePositions[s]!).dx * lb.width;
        final rx = rb.left + sitePos('R', sitePositions[s]!).dx * rb.width;
        for (double x = lx + 12; x < rx - 12; x += 7) {
          if ((x - midX).abs() < 26) continue;
          canvas.drawLine(Offset(x, y), Offset(math.min(x + 3.5, rx - 12), y), dash);
        }
      }
      _text(canvas, v == null ? '—' : '${fmtSigned(v)}°', Offset(midX, y + 10),
          12, over ? Colors.white : fg.text,
          bg: over ? Tok.alert : fg.surface2, pad: 5);
    }
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color color, {Color? bg, double pad = 3}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: T.mono(size, color: color, spacing: 0.04)),
      textDirection: TextDirection.ltr,
    )..layout();
    final topLeft = center - Offset(tp.width / 2, tp.height / 2);
    if (bg != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(topLeft.dx - pad, topLeft.dy - pad / 2, tp.width + pad * 2, tp.height + pad), const Radius.circular(99)),
        Paint()..color = bg,
      );
    }
    tp.paint(canvas, topLeft);
  }

  @override
  bool shouldRepaint(_HeatPainter old) => true;
}

/// Pressure legend bar (thermal gradient 0..scale kPa).
class PressureLegend extends StatelessWidget {
  const PressureLegend({super.key, required this.scaleKpa, required this.label});
  final double scaleKpa;
  final String label;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label.toUpperCase(), style: T.mono(10.5, color: fg.muted)),
      const SizedBox(height: 6),
      Container(
        height: 8,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          gradient: const LinearGradient(colors: Tok.thermal),
        ),
      ),
      const SizedBox(height: 4),
      Row(children: [
        Text('0 kPa', style: T.mono(10, color: fg.muted)),
        const Spacer(),
        Text('${scaleKpa.round()}+ kPa', style: T.mono(10, color: fg.muted)),
      ]),
    ]);
  }
}
