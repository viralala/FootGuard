import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/scaffold.dart';

const _siteColors = {'hallux': Color(0xFF5B8CFF), 'met1': Color(0xFFFF6A2B), 'heel': Color(0xFFB07CFF)};

class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key});

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  List<Map<String, dynamic>> _days = [];

  String _summary(AppState app) {
    if (_days.isEmpty) return app.t('trends.title');
    final last = _days.last;
    return '${app.t('trends.title')}. ${app.t('trends.dt_chart')}: '
        '${['hallux', 'met1', 'heel'].map((s) => '${app.t('sites.$s')} ${fmtSigned(last['dt_$s'])}').join(', ')}. '
        '${app.t('trends.threshold')}. ${app.t('shoes.steps')} ${fmtInt(last['steps'])}.';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return FgScaffold(
      title: app.t('trends.title'),
      summary: () => _summary(app),
      bottomPad: 24,
      body: AsyncView<List<Map<String, dynamic>>>(
        load: () async => asL((await app.api.getMap('/api/me/trends', query: {'days': '30'}))['days']),
        onData: (d) => _days = d,
        builder: (context, days, reload) {
          if (days.isEmpty) return Center(child: Text(app.t('common.no_data'), style: T.body(18, color: fg.muted)));
          final labels = days.map((d) => dayMonth(parseTs(d['day']))).toList();
          final step = math.max(1, (days.length / 4).ceil());
          Widget bottomTitle(double v, TitleMeta meta) {
            final i = v.round();
            // Bar charts ask for every bar regardless of `interval`, so thin the labels here too.
            if (i < 0 || i >= labels.length || v != i.toDouble() || i % step != 0) return const SizedBox();
            return SideTitleWidget(meta: meta, child: Text(labels[i], style: T.mono(9.5, color: fg.muted, spacing: 0)));
          }

          Widget leftTitle(double v, TitleMeta meta) =>
              SideTitleWidget(meta: meta, child: Text(meta.formattedValue, style: T.mono(9.5, color: fg.muted, spacing: 0)));

          final interval = step.toDouble();
          FlTitlesData titles({double? leftInterval, double reserved = 34}) => FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 26, interval: interval, getTitlesWidget: bottomTitle)),
                leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                        showTitles: true, reservedSize: reserved, interval: leftInterval, getTitlesWidget: leftTitle)),
              );
          final grid = FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(color: fg.line, strokeWidth: 1),
          );

          // ΔT chart
          double maxAbs = 2.2;
          for (final d in days) {
            for (final s in ['hallux', 'met1', 'heel']) {
              final v = asD(d['dt_$s']);
              if (v != null) maxAbs = math.max(maxAbs, v.abs());
            }
          }
          final yMax = (maxAbs + 0.8).ceilToDouble();
          final dtChart = LineChart(LineChartData(
            minX: 0,
            maxX: (days.length - 1).toDouble(),
            minY: -yMax,
            maxY: yMax,
            gridData: grid,
            borderData: FlBorderData(show: false),
            titlesData: titles(leftInterval: yMax > 4 ? 2 : 1),
            rangeAnnotations: RangeAnnotations(horizontalRangeAnnotations: [
              HorizontalRangeAnnotation(y1: 2.2, y2: yMax, color: Tok.alert.withValues(alpha: 0.12)),
              HorizontalRangeAnnotation(y1: -yMax, y2: -2.2, color: Tok.alert.withValues(alpha: 0.12)),
            ]),
            extraLinesData: ExtraLinesData(horizontalLines: [
              for (final y in [2.2, -2.2])
                HorizontalLine(y: y, color: Tok.alert.withValues(alpha: 0.8), strokeWidth: 1, dashArray: [5, 4]),
            ]),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => fg.surface2,
                getTooltipItems: (spots) => spots
                    .map((s) => LineTooltipItem('${fmtSigned(s.y)}°', T.mono(11, color: s.bar.color ?? fg.text)))
                    .toList(),
              ),
            ),
            lineBarsData: [
              for (final s in ['hallux', 'met1', 'heel'])
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < days.length; i++)
                      asD(days[i]['dt_$s']) == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), asD(days[i]['dt_$s'])!),
                  ],
                  isCurved: true,
                  curveSmoothness: 0.2,
                  color: _siteColors[s],
                  barWidth: 2.4,
                  dotData: const FlDotData(show: false),
                ),
            ],
          ));

          // Steps
          final maxSteps = days.map((d) => asD(d['steps']) ?? 0).fold<double>(0, math.max);
          final stepsChart = BarChart(BarChartData(
            maxY: maxSteps <= 0 ? 1000 : maxSteps * 1.15,
            gridData: grid,
            borderData: FlBorderData(show: false),
            titlesData: titles(reserved: 40),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => fg.surface2,
                getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(fmtInt(rod.toY), T.mono(11, color: fg.text)),
              ),
            ),
            barGroups: [
              for (var i = 0; i < days.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: asD(days[i]['steps']) ?? 0,
                    width: math.max(3, 220 / days.length),
                    borderRadius: BorderRadius.circular(3),
                    color: Tok.series[0].withValues(alpha: 0.45 + 0.55 * ((asD(days[i]['steps']) ?? 0) / (maxSteps <= 0 ? 1 : maxSteps)).clamp(0.0, 1.0)),
                  ),
                ]),
            ],
          ));

          // Fasting glucose
          final gSpots = [
            for (var i = 0; i < days.length; i++)
              if (asD(days[i]['fasting_glucose']) != null) FlSpot(i.toDouble(), asD(days[i]['fasting_glucose'])!),
          ];
          final gMax = gSpots.fold<double>(200, (m, s) => math.max(m, s.y)) + 20;
          final gMin = math.max(0.0, gSpots.fold<double>(70, (m, s) => math.min(m, s.y)) - 20);
          final glucoseChart = LineChart(LineChartData(
            minX: 0,
            maxX: (days.length - 1).toDouble(),
            minY: gMin,
            maxY: gMax,
            gridData: grid,
            borderData: FlBorderData(show: false),
            titlesData: titles(reserved: 40),
            rangeAnnotations: RangeAnnotations(horizontalRangeAnnotations: [
              HorizontalRangeAnnotation(y1: math.max(gMin, 70), y2: math.min(gMax, 180), color: Tok.mint.withValues(alpha: 0.08)),
            ]),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => fg.surface2,
                getTooltipItems: (spots) =>
                    spots.map((s) => LineTooltipItem(s.y.toStringAsFixed(0), T.mono(11, color: fg.text))).toList(),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: gSpots,
                isCurved: false,
                color: Tok.series[3],
                barWidth: 2,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (s, p, b, i) =>
                      FlDotCirclePainter(radius: 3, color: Tok.series[3], strokeWidth: 0, strokeColor: Colors.transparent),
                ),
              ),
            ],
          ));

          Widget chartPanel(String title, Widget chart, {Widget? legend, double h = 200}) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Panel(
                  padding: const EdgeInsets.fromLTRB(10, 14, 16, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(left: 6), child: MonoLabel(title)),
                    if (legend != null) Padding(padding: const EdgeInsets.fromLTRB(6, 8, 0, 0), child: legend),
                    const SizedBox(height: 12),
                    SizedBox(height: h, child: chart),
                  ]),
                ),
              );

          final latestStatus = days.lastWhere((d) => d['status'] != null, orElse: () => {})['status'] as String?;
          return ListView(
            padding: FgScaffold.pad(40),
            children: [
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: MonoLabel('${days.first['day']} → ${days.last['day']}')),
                SourceTag((asD(days.last['live_fraction']) ?? 0) > 0 ? 'mixed' : 'simulated'),
              ]),
              SectionLabel(app.t('trends.dt_chart')),
              chartPanel(
                app.t('trends.dt_chart'),
                dtChart,
                h: 220,
                legend: Wrap(spacing: 14, runSpacing: 6, children: [
                  for (final s in ['hallux', 'met1', 'heel'])
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 14, height: 3, color: _siteColors[s]),
                      const SizedBox(width: 6),
                      Text(app.t('sites.$s'), style: T.body(14)),
                    ]),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 14, height: 10, color: Tok.alert.withValues(alpha: 0.25)),
                    const SizedBox(width: 6),
                    Text(app.t('trends.threshold'), style: T.body(14)),
                  ]),
                ]),
              ),
              SectionLabel(app.t('trends.steps_chart')),
              chartPanel(app.t('trends.steps_chart'), stepsChart, h: 170),
              SectionLabel(app.t('trends.glucose_chart')),
              gSpots.isEmpty
                  ? Panel(child: Text(app.t('trends.no_glucose'), style: T.body(17, color: fg.muted)))
                  : chartPanel(app.t('trends.glucose_chart'), glucoseChart, h: 170),
              SectionLabel(app.t('trends.status_chart'), trailing: latestStatus == null ? null : StatusChip(latestStatus)),
              _StatusTimeline(days: days),
              const SizedBox(height: 12),
              Text(app.t('common.screening_note'), style: T.body(15.5, color: fg.muted)),
            ],
          );
        },
      ),
    );
  }
}

class _StatusTimeline extends StatelessWidget {
  const _StatusTimeline({required this.days});
  final List<Map<String, dynamic>> days;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final used = days.map((d) => d['status']).whereType<String>().toSet();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 34,
          child: Row(children: [
            for (final d in days)
              Expanded(
                child: Tooltip(
                  message: '${d['day']} · ${d['status'] == null ? '—' : app.t('status.${d['status']}')}',
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: d['status'] == null ? fg.line : Tok.status(d['status'] as String),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [
          MonoLabel(dayMonth(parseTs(days.first['day'])), size: 10),
          const Spacer(),
          MonoLabel(dayMonth(parseTs(days.last['day'])), size: 10),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in ['urgent', 'review', 'watch', 'no_change', 'insufficient_data'])
            if (used.contains(s)) StatusChip(s),
          if (days.any((d) => d['status'] == null))
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, color: fg.line),
              const SizedBox(width: 6),
              MonoLabel(app.t('trends.not_scored'), size: 10),
            ]),
        ]),
      ]),
    );
  }
}
