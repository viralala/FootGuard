import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/scaffold.dart';

/// Shared building blocks for the care-team portal. Same design language as the patient app
/// (charcoal / bone canvas, Anton titles, mono caps labels, solid colour cards) but denser: clinicians scan tables.

const wideBreakpoint = 900.0;

bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= wideBreakpoint;

/// Lets pages switch sections, open a patient, or ask every page to reload.
class DocScope extends InheritedWidget {
  const DocScope({super.key, required this.go, required this.openPatient, required this.refresh, required super.child});

  final ValueChanged<int> go;
  final void Function(BuildContext context, int patientId) openPatient;
  final ValueNotifier<int> refresh;

  static DocScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<DocScope>()!;
  static DocScope? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<DocScope>();

  void bump() => refresh.value++;

  @override
  bool updateShouldNotify(DocScope old) => false;
}

/// Page body: eyebrow + Anton title + actions, then content, centred up to [maxWidth].
class DocPage extends StatelessWidget {
  const DocPage({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.children,
    this.actions = const [],
    this.onRefresh,
    this.maxWidth = 1240,
  });

  final String eyebrow;
  final String title;
  final List<Widget> actions;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final wide = isWide(context);
    final pad = wide ? 40.0 : 20.0;
    final list = ListView(
      padding: EdgeInsets.fromLTRB(pad, wide ? 36 : 18, pad, wide ? 56 : 120),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.end,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    MonoLabel(eyebrow, size: 11.5, color: fg.accent),
                    const SizedBox(height: 8),
                    Text(title.toUpperCase(), style: T.display(wide ? 64 : 42, color: fg.text, height: 1.0)),
                  ]),
                  if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ),
              SizedBox(height: wide ? 28 : 20),
              for (var i = 0; i < children.length; i++) PopIn(delayMs: 40 * i, child: children[i]),
            ]),
          ),
        ),
      ],
    );
    if (onRefresh == null) return list;
    return RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

enum DocTone { primary, secondary, danger, mint, ghost }

/// Compact clinician button (44 px). Patient screens keep the 56+ px BigButton.
class DocButton extends StatelessWidget {
  const DocButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.tone = DocTone.secondary,
    this.busy = false,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final DocTone tone;
  final bool busy;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    late Color bg, ink;
    BorderSide side = BorderSide.none;
    switch (tone) {
      case DocTone.primary:
        bg = fg.text;
        ink = fg.ink;
      case DocTone.secondary:
        bg = fg.surface2;
        ink = fg.text;
        side = BorderSide(color: fg.line);
      case DocTone.danger:
        bg = Tok.red;
        ink = Tok.onCard;
      case DocTone.mint:
        bg = Tok.green;
        ink = Tok.onCard;
      case DocTone.ghost:
        bg = Colors.transparent;
        ink = fg.text;
        side = BorderSide(color: fg.isDark ? const Color(0x42FBF8F3) : const Color(0x47191919));
    }
    final disabled = onPressed == null || busy;
    return Opacity(
      opacity: disabled && !busy ? 0.45 : 1,
      child: Pressable(
        enabled: !disabled,
        lift: 2,
        pressScale: 0.97,
        child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tok.rPill), side: side),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: dense ? 38 : 46),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: dense ? 14 : 20, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (busy)
                  SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: ink))
                else if (icon != null)
                  Icon(icon, size: dense ? 16 : 18, color: ink),
                if (busy || icon != null) const SizedBox(width: 8),
                Flexible(
                  child: Text(label.toUpperCase(),
                      style: T.mono(dense ? 11 : 12, color: ink, weight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ]),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Selectable filter pill with an optional count and colour dot.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.selected, required this.onTap, this.count, this.color});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Tok.rPill),
        child: AnimatedContainer(
          duration: Tok.fast,
          curve: Tok.easeStrong,
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? fg.text : fg.surface,
            borderRadius: BorderRadius.circular(Tok.rPill),
            border: Border.all(color: selected ? fg.text : fg.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (color != null) ...[
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(label.toUpperCase(),
                  style: T.mono(11.5, color: selected ? fg.ink : fg.text), overflow: TextOverflow.ellipsis),
            ),
            if (count != null) ...[
              const SizedBox(width: 8),
              Text('$count', style: T.mono(11.5, color: selected ? fg.ink : fg.muted, weight: FontWeight.w700)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// KPI tile: mono label, big Anton number, optional sub line.
class Kpi extends StatelessWidget {
  const Kpi({super.key, required this.label, required this.value, this.sub, this.color, this.width = 170});

  final String label;
  final String value;
  final String? sub;
  final Color? color;
  final double width;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return SizedBox(
      width: width,
      child: Panel(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          MonoLabel(label, size: 10.5),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: T.display(44, color: color == null ? fg.text : legible(context, color!))),
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(sub!, style: T.body(13.5, color: fg.muted, height: 1.25), maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ]),
      ),
    );
  }
}

/// Personal z-score bar centred on 0. |z| >= 2 is highlighted in the thermal orange.
class ZBar extends StatelessWidget {
  const ZBar({super.key, required this.z, this.max = 6, this.width = 140});

  final double? z;
  final double max;
  final double width;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final v = z;
    final c = v == null
        ? fg.muted
        : v.abs() >= 4
            ? Tok.alert
            : v.abs() >= 2
                ? Tok.review
                : fg.ok;
    return SizedBox(
      width: width,
      height: 14,
      child: CustomPaint(painter: _ZPainter(v, max, c, fg.line)),
    );
  }
}

class _ZPainter extends CustomPainter {
  _ZPainter(this.z, this.max, this.color, this.track);
  final double? z, max;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.width / 2;
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(0, size.height / 2 - 3, size.width, 6), const Radius.circular(3));
    canvas.drawRRect(r, Paint()..color = track.withValues(alpha: 0.6));
    // ±2 markers
    final m = Paint()
      ..color = track
      ..strokeWidth = 1;
    for (final k in [-2.0, 2.0]) {
      final x = mid + (k / max!) * mid;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), m);
    }
    canvas.drawLine(Offset(mid, 0), Offset(mid, size.height), m..strokeWidth = 1.5);
    if (z == null) return;
    final v = z!.clamp(-max!, max!);
    final x = mid + (v / max!) * mid;
    final rect = Rect.fromLTRB(math.min(mid, x), size.height / 2 - 4, math.max(mid, x), size.height / 2 + 4);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ZPainter old) => old.z != z || old.color != color || old.track != track;
}

Color severityColor(String? s) {
  switch (s) {
    case 'urgent':
      return Tok.urgent;
    case 'high':
      return Tok.review;
    case 'medium':
      return Tok.watch;
    default:
      return Tok.insufficient;
  }
}

/// Severity pill for alerts (urgent / high / medium / low).
class SeverityChip extends StatelessWidget {
  const SeverityChip(this.severity, {super.key});
  final String? severity;

  @override
  Widget build(BuildContext context) {
    final c = severityColor(severity);
    final ink = severity == 'urgent' ? statusInk(context, 'urgent') : (severity == 'high' ? statusInk(context, 'review') : (severity == 'medium' ? statusInk(context, 'watch') : context.fg.muted));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(Tok.rPill),
        border: Border.all(color: c.withValues(alpha: 0.7)),
      ),
      child: Text((severity ?? '—').toUpperCase(), style: T.mono(10.5, color: ink)),
    );
  }
}

/// Small neutral tag (mono caps, outlined).
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final c = color ?? fg.muted;
    final ink = color == null || fg.isDark ? c : Color.lerp(c, Colors.black, 0.4)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(Tok.rPill), border: Border.all(color: c.withValues(alpha: 0.7))),
      child: Text(text.toUpperCase(), style: T.mono(10, color: ink), maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// Friendly empty state.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, this.body, this.icon = Icons.inbox_outlined});

  final String title;
  final String? body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(children: [
        Icon(icon, size: 34, color: fg.muted),
        const SizedBox(height: 10),
        Text(title, style: T.serif(28, color: fg.text), textAlign: TextAlign.center),
        if (body != null) ...[
          const SizedBox(height: 6),
          Text(body!, style: T.body(15.5, color: fg.muted), textAlign: TextAlign.center),
        ],
      ]),
    );
  }
}

/// Inline error with retry, for sections inside a page.
class InlineError extends StatelessWidget {
  const InlineError({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Panel(
      color: Tok.alert.withValues(alpha: 0.1),
      child: Row(children: [
        Icon(Icons.error_outline_rounded, color: fg.danger),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: T.body(15.5, color: fg.text))),
        if (onRetry != null) DocButton(label: 'Retry', icon: Icons.refresh_rounded, onPressed: onRetry, dense: true),
      ]),
    );
  }
}

/// A simple data table that scrolls sideways when the screen is narrow.
class DocTable extends StatelessWidget {
  const DocTable({super.key, required this.columns, required this.rows, this.minWidth = 640, this.flex, this.highlight});

  final List<String> columns;
  final List<List<Widget>> rows;
  final double minWidth;
  final List<int>? flex;
  final bool Function(int row)? highlight;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return LayoutBuilder(builder: (context, c) {
      final w = math.max(c.maxWidth, minWidth);
      final widths = <int, TableColumnWidth>{
        for (var i = 0; i < columns.length; i++) i: FlexColumnWidth((flex != null ? flex![i] : 1).toDouble()),
      };
      final table = SizedBox(
        width: w,
        child: Table(
          columnWidths: widths,
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: fg.line))),
              children: [
                for (final h in columns)
                  Padding(padding: const EdgeInsets.fromLTRB(16, 14, 8, 14), child: MonoLabel(h, size: 10.5)),
              ],
            ),
            for (var r = 0; r < rows.length; r++)
              TableRow(
                decoration: BoxDecoration(
                  color: (highlight?.call(r) ?? false) ? Tok.review.withValues(alpha: fg.isDark ? 0.08 : 0.12) : null,
                  border: Border(bottom: BorderSide(color: fg.line.withValues(alpha: 0.6))),
                ),
                children: [
                  for (final cell in rows[r])
                    Padding(padding: const EdgeInsets.fromLTRB(16, 12, 8, 12), child: cell),
                ],
              ),
          ],
        ),
      );
      return Panel(
        padding: EdgeInsets.zero,
        child: c.maxWidth >= minWidth
            ? table
            : SingleChildScrollView(scrollDirection: Axis.horizontal, child: table),
      );
    });
  }
}

/// Cell text helpers.
Widget cellText(BuildContext context, String s, {bool mono = false, Color? color, bool bold = false, int maxLines = 3}) {
  final fg = context.fg;
  return Text(s,
      style: mono
          ? T.mono(12, color: color == null ? fg.text : legible(context, color), spacing: 0.02, weight: bold ? FontWeight.w700 : null)
          : T.body(15, color: color == null ? fg.text : legible(context, color), weight: bold ? FontWeight.w700 : null, height: 1.3),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis);
}

/// One series for [TrendChart].
class Series {
  const Series(this.label, this.color, this.values, {this.dashed = false});
  final String label;
  final Color color;
  final List<double?> values;
  final bool dashed;
}

/// Line chart for daily trends: x = day index, labelled with d MMM.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.title,
    required this.days,
    required this.series,
    this.threshold,
    this.thresholdLabel,
    this.height = 200,
    this.format,
    this.band,
  });

  final String title;
  final List<DateTime?> days;
  final List<Series> series;
  final double? threshold;
  final String? thresholdLabel;
  final double height;
  final String Function(double v)? format;
  final (double, double)? band;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final all = [for (final s in series) ...s.values.whereType<double>()];
    final hasData = all.isNotEmpty;
    var lo = hasData ? all.reduce(math.min) : 0.0;
    var hi = hasData ? all.reduce(math.max) : 1.0;
    if (threshold != null) {
      lo = math.min(lo, threshold!);
      hi = math.max(hi, threshold!);
    }
    if (band != null) {
      lo = math.min(lo, band!.$1);
      hi = math.max(hi, band!.$2);
    }
    if (hi - lo < 1e-6) {
      hi += 1;
      lo -= 1;
    }
    final padY = (hi - lo) * 0.12;
    final fmt = format ?? (double v) => v.abs() >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    final n = days.length;
    final step = math.max(1, (n / 6).ceil());
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 18, 20, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            MonoLabel(title),
            for (final s in series)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 12, height: 3, color: s.color),
                const SizedBox(width: 6),
                Text(s.label, style: T.mono(10.5, color: fg.muted, spacing: 0.02)),
              ]),
            if (threshold != null && thresholdLabel != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 12, height: 1.5, color: Tok.alert),
                const SizedBox(width: 6),
                Text(thresholdLabel!, style: T.mono(10.5, color: fg.muted, spacing: 0.02)),
              ]),
          ]),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: height,
          child: !hasData || n < 2
              ? Center(child: MonoLabel('No data in this window'))
              : LineChart(LineChartData(
                  minX: 0,
                  maxX: (n - 1).toDouble(),
                  minY: lo - padY,
                  maxY: hi + padY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(color: fg.line.withValues(alpha: 0.6), strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  rangeAnnotations: band == null
                      ? const RangeAnnotations()
                      : RangeAnnotations(horizontalRangeAnnotations: [
                          HorizontalRangeAnnotation(y1: band!.$1, y2: band!.$2, color: Tok.mint.withValues(alpha: 0.08)),
                        ]),
                  extraLinesData: threshold == null
                      ? const ExtraLinesData()
                      : ExtraLinesData(horizontalLines: [
                          HorizontalLine(y: threshold!, color: Tok.alert.withValues(alpha: 0.8), strokeWidth: 1.2, dashArray: [6, 4]),
                        ]),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 44,
                        getTitlesWidget: (v, meta) {
                          if (v == meta.min || v == meta.max) return const SizedBox.shrink();
                          return Text(fmt(v), style: T.mono(9.5, color: fg.muted, spacing: 0));
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        interval: 1,
                        getTitlesWidget: (v, meta) {
                          final i = v.round();
                          if (v != i.toDouble() || i < 0 || i >= n) return const SizedBox.shrink();
                          if (i % step != 0 && i != n - 1) return const SizedBox.shrink();
                          if (i != n - 1 && n - 1 - i < step) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(dayMonth(days[i]), style: T.mono(9.5, color: fg.muted, spacing: 0)),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => fg.surface2,
                      getTooltipItems: (spots) => spots
                          .map((s) => LineTooltipItem(
                              '${dayMonth(days[s.x.round()])}  ${fmt(s.y)}', T.mono(10.5, color: s.bar.color ?? fg.text, spacing: 0)))
                          .toList(),
                    ),
                  ),
                  lineBarsData: [
                    for (final s in series)
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < n; i++)
                            s.values.length > i && s.values[i] != null ? FlSpot(i.toDouble(), s.values[i]!) : FlSpot.nullSpot,
                        ],
                        isCurved: true,
                        curveSmoothness: 0.15,
                        preventCurveOverShooting: true,
                        color: s.color,
                        barWidth: 2.2,
                        dashArray: s.dashed ? [5, 4] : null,
                        dotData: FlDotData(show: s.values.whereType<double>().length < 3),
                      ),
                  ],
                )),
        ),
      ]),
    );
  }
}

/// Confirm dialog in the house style.
Future<bool> confirm(BuildContext context, {required String title, required String body, String ok = 'Confirm', bool danger = false}) async {
  final fg = context.fg;
  final r = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: T.serif(28, color: fg.text)),
      content: Text(body, style: T.body(16, color: fg.text)),
      actions: [
        DocButton(label: 'Cancel', tone: DocTone.ghost, onPressed: () => Navigator.pop(context, false)),
        DocButton(label: ok, tone: danger ? DocTone.danger : DocTone.primary, onPressed: () => Navigator.pop(context, true)),
      ],
    ),
  );
  return r ?? false;
}

String titleCase(String s) => s
    .replaceAll('_', ' ')
    .split(' ')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

String pct(dynamic v, {int digits = 0}) {
  final d = asD(v);
  return d == null ? '—' : '${d.toStringAsFixed(digits)}%';
}

String relTime(DateTime? t) {
  if (t == null) return '—';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  return '${d.inDays} d ago';
}

/// Loads data like [AsyncView] and also reloads whenever the portal's refresh notifier fires
/// (e.g. after a demo injection or an alert action elsewhere).
class DocAsync<D> extends StatefulWidget {
  const DocAsync({super.key, required this.load, required this.builder});

  final Future<D> Function() load;
  final Widget Function(BuildContext context, D data, Future<void> Function() reload) builder;

  @override
  State<DocAsync<D>> createState() => DocAsyncState<D>();
}

class DocAsyncState<D> extends State<DocAsync<D>> {
  final _key = GlobalKey<AsyncViewState<D>>();
  ValueNotifier<int>? _n;

  Future<void> reload() => _key.currentState?.reload() ?? Future.value();

  void _bump() => reload();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final n = DocScope.maybeOf(context)?.refresh;
    if (n != _n) {
      _n?.removeListener(_bump);
      _n = n?..addListener(_bump);
    }
  }

  @override
  void dispose() {
    _n?.removeListener(_bump);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AsyncView<D>(key: _key, load: widget.load, builder: widget.builder);
}
