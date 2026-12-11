import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/foot_heat_map.dart';
import '../widgets/scaffold.dart';
import '../widgets/status_disc.dart';
import 'doc_kit.dart';

/// One patient, for the care team: tabs for overview, foot map, trends, baseline, symptoms,
/// care plan, notes and chat. Every number here is screening output; the clinician decides.
class PatientDetailPage extends StatefulWidget {
  const PatientDetailPage({super.key, required this.patientId});

  final int patientId;

  @override
  State<PatientDetailPage> createState() => _PatientDetailPageState();
}

class _PatientDetailPageState extends State<PatientDetailPage> {
  final _async = GlobalKey<DocAsyncState<Json>>();
  bool _reassessing = false;

  static const _tabs = ['Overview', 'Foot', 'Trends', 'Baseline', 'Symptoms & tests', 'Care plan', 'Notes', 'Chat'];

  Future<void> _reassess() async {
    final app = context.read<AppState>();
    setState(() => _reassessing = true);
    try {
      final a = asM(await app.api.post('/api/doctor/patients/${widget.patientId}/reassess', {}, const Duration(seconds: 60)));
      if (!mounted) return;
      toast(context, 'Re-assessed: ${app.t('status.${a['status']}')}');
      DocScope.maybeOf(context)?.bump();
      await _async.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _reassessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final wide = isWide(context);
    return DocAsync<Json>(
      key: _async,
      load: () => app.api.getMap('/api/doctor/patients/${widget.patientId}', query: {'lang': app.apiLang}),
      builder: (context, d, reload) {
        final card = asM(d['card']);
        final a = d['assessment'] == null ? null : asM(d['assessment']);
        final status = (a?['status'] ?? card['status']) as String?;
        return DefaultTabController(
          length: _tabs.length,
          child: Scaffold(
            appBar: AppBar(
              toolbarHeight: wide ? 92 : 76,
              titleSpacing: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: app.t('common.back'),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                MonoLabel(
                  '${card['age'] ?? '—'} Y · ${card['sex'] ?? ''} · ${card['diabetes_type'] ?? ''} · RISK ${card['risk_group'] ?? '—'} · ${(card['language'] ?? '').toString().toUpperCase()}',
                  size: 10,
                ),
                const SizedBox(height: 4),
                Text((card['name'] as String? ?? '—').toUpperCase(),
                    style: T.display(wide ? 44 : 30, color: fg.text), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
              actions: [
                if (wide) ...[StatusChip(status, large: true), const SizedBox(width: 10)],
                if (asM(d['user'])['phone'] != null && wide) ...[
                  DocButton(
                      label: 'Call',
                      icon: Icons.call_rounded,
                      tone: DocTone.ghost,
                      onPressed: () => callNumber(asM(d['user'])['phone'] as String?)),
                  const SizedBox(width: 8),
                ],
                Tooltip(
                  message: 'Run rules + ML again on today\'s data',
                  child: DocButton(
                    label: wide ? 'Re-assess' : 'Re-run',
                    icon: Icons.autorenew_rounded,
                    tone: DocTone.primary,
                    busy: _reassessing,
                    onPressed: _reassess,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(49),
                child: Container(
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: fg.line))),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      dividerColor: Colors.transparent,
                      indicatorColor: Tok.series[1],
                      indicatorWeight: 2.5,
                      labelColor: fg.text,
                      unselectedLabelColor: fg.muted,
                      labelStyle: T.mono(11.5, weight: FontWeight.w700),
                      unselectedLabelStyle: T.mono(11.5),
                      tabs: [for (final t in _tabs) Tab(text: t.toUpperCase())],
                    ),
                  ),
                ),
              ),
            ),
            body: TabBarView(children: [
              _Tab(child: _Overview(d: d, onReload: reload)),
              _Tab(child: _FootTab(patientId: widget.patientId)),
              _Tab(child: _TrendsTab(patientId: widget.patientId, plan: asM(d['care_plan']))),
              _Tab(child: _BaselineTab(patientId: widget.patientId)),
              _Tab(child: _SymptomsTab(d: d)),
              _Tab(child: _CarePlanTab(patientId: widget.patientId, plan: asM(d['care_plan']), onSaved: reload)),
              _Tab(child: _NotesTab(patientId: widget.patientId, notes: asL(d['notes']), onSaved: reload)),
              _ChatTab(patientId: widget.patientId, patientUserId: asI(asM(d['user'])['id'])),
            ]),
          ),
        );
      },
    );
  }
}

/// Scrollable, centred tab body.
class _Tab extends StatelessWidget {
  const _Tab({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 32 : 14, 18, wide ? 32 : 14, wide ? 40 : 120),
      children: [
        Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1180), child: child)),
      ],
    );
  }
}

// ---------------------------------------------------------------- Overview

class _Overview extends StatelessWidget {
  const _Overview({required this.d, required this.onReload});
  final Json d;
  final Future<void> Function() onReload;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final a = d['assessment'] == null ? null : asM(d['assessment']);
    final card = asM(d['card']);
    if (a == null) {
      return const EmptyState(
        title: 'Not Assessed Today',
        body: 'Press Re-assess to run the rules and the model on today\'s data.',
        icon: Icons.hourglass_empty_rounded,
      );
    }
    final status = a['status'] as String?;
    final expl = asL(a['explanation']);
    final rules = asL(a['rule_hits']);
    final recs = asL(a['recommendations']);
    final dq = asM(a['data_quality']);
    final alerts = asL(d['alerts']).where((x) => x['status'] != 'closed').toList();

    final header = Panel(
      padding: const EdgeInsets.all(18),
      child: Wrap(spacing: 22, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
        StatusDisc(
          size: 132,
          status: status,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('PCTL', style: TextStyle(fontFamily: Tok.mono, fontSize: 10, letterSpacing: 1.2, color: Tok.onCard2)),
            Text(asD(a['anomaly_percentile']) == null ? '—' : 'P${asD(a['anomaly_percentile'])!.round()}',
                style: T.display(36, color: Tok.onCard)),
          ]),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            StatusChip(status, large: true),
            const SizedBox(height: 10),
            Text(a['screening_note'] as String? ?? '', style: T.body(16, color: fg.muted)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, children: [
              Tag('DAY ${a['day'] ?? '—'}'),
              Tag(a['is_anomaly'] == true ? 'ML: UNUSUAL' : 'ML: WITHIN USUAL',
                  color: a['is_anomaly'] == true ? Tok.alert : null),
              Tag('SCORE ${fmtNum(a['anomaly_score'], digits: 3)}'),
              Tag('BASELINE ${dq['baseline_days'] ?? '—'} D'),
              Tag('FRAMES ${dq['frames'] ?? '—'}'),
              Tag('FAULT ${fmtNum(dq['fault_pct'], digits: 1)}%'),
              if (dq['ml_available'] == false) Tag('ML OFF: ${dq['ml_reason'] ?? ''}', color: Tok.review),
            ]),
            const SizedBox(height: 8),
            MonoLabel('MODEL ${a['model_version'] ?? 'none'}', size: 9.5),
          ]),
        ),
      ]),
    );

    final explTable = expl.isEmpty
        ? const EmptyState(
            title: 'Nothing Stands Out',
            body: 'No feature is 2 or more spreads away from this patient\'s usual. This is not a clean bill of health.',
            icon: Icons.check_circle_outline_rounded,
          )
        : DocTable(
            columns: const ['Feature', 'Today', 'Usual', 'z (personal)', ''],
            flex: const [4, 2, 2, 3, 1],
            minWidth: 620,
            rows: [
              for (final e in expl)
                [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    cellText(context, e['label'] as String? ?? e['feature'] as String? ?? ''),
                    MonoLabel('${e['group'] ?? ''} · ${e['feature']}', size: 9),
                  ]),
                  cellText(context, fmtNum(e['value'], digits: 2), mono: true, bold: true),
                  cellText(context, fmtNum(e['usual'], digits: 2), mono: true, color: fg.muted),
                  Row(children: [
                    Flexible(child: ZBar(z: asD(e['z']))),
                  ]),
                  cellText(context, fmtSigned(e['z'], digits: 1), mono: true, bold: true),
                ],
            ],
          );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      header,
      const SectionLabel('Why the model flagged this · today vs this patient\'s usual'),
      explTable,
      const SectionLabel('Rule hits · rules always win over the model'),
      if (rules.isEmpty)
        const EmptyState(title: 'No Rule Fired', icon: Icons.rule_rounded)
      else
        Column(children: [
          for (final r in rules)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 4,
                    height: 40,
                    decoration: BoxDecoration(color: Tok.status(r['level'] as String?), borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(r['trigger'].toString().toUpperCase(), style: T.mono(11, color: fg.muted)),
                        StatusChip(r['level'] as String?),
                        if (r['severity'] != null) SeverityChip(r['severity'] as String?),
                        if (r['source'] == 'ml') const Tag('ML'),
                        if (r['auto_book'] == true) Tag('AUTO-REFERRAL', color: Tok.series[1]),
                      ]),
                      const SizedBox(height: 6),
                      Text(r['message'] as String? ?? '', style: T.body(15.5, color: fg.text, height: 1.3)),
                    ]),
                  ),
                ]),
              ),
            ),
        ]),
      const SectionLabel('Recommendations sent to the patient'),
      if (recs.isEmpty)
        const EmptyState(title: 'No Recommendations', icon: Icons.chat_bubble_outline_rounded)
      else
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 760 ? 2 : 1;
          final w = (c.maxWidth - 12 * (cols - 1)) / cols;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (var i = 0; i < recs.length; i++)
              SizedBox(
                width: w,
                child: MessageCard(
                  from: 'FROM: ${recs[i]['kind'] ?? 'footguard'} · ${recs[i]['id'] ?? ''}',
                  body: recs[i]['text'] as String? ?? '',
                  tone: switch (recs[i]['kind']) {
                    'urgent' => CardTone.alert,
                    'review' => CardTone.violet,
                    _ => CardTone.dark,
                  },
                  delayMs: 40 * i,
                ),
              ),
          ]);
        }),
      SectionLabel('Open & acknowledged alerts (${alerts.length})'),
      if (alerts.isEmpty)
        const EmptyState(title: 'No Open Alerts', icon: Icons.notifications_none_rounded)
      else
        Column(children: [
          for (final x in alerts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AlertRow(alert: x, showPatient: false, onChanged: onReload),
            ),
        ]),
      const SizedBox(height: 10),
      Text('Card: ${card['open_alerts']} open alerts · last sync ${relTime(parseTs(card['last_sync']))}',
          style: T.mono(10.5, color: fg.muted)),
      Text(app.t('common.not_a_diagnosis'), style: T.mono(10.5, color: fg.muted)),
    ]);
  }
}

/// One alert with acknowledge / close actions. Shared with the alerts inbox.
class AlertRow extends StatefulWidget {
  const AlertRow({super.key, required this.alert, required this.onChanged, this.showPatient = true});

  final Json alert;
  final Future<void> Function() onChanged;
  final bool showPatient;

  @override
  State<AlertRow> createState() => _AlertRowState();
}

class _AlertRowState extends State<AlertRow> {
  String? _busy;

  Future<void> _act(String what) async {
    final app = context.read<AppState>();
    setState(() => _busy = what);
    try {
      await app.api.post('/api/doctor/alerts/${widget.alert['id']}/$what');
      if (!mounted) return;
      toast(context, what == 'ack' ? 'Alert acknowledged' : 'Alert closed');
      DocScope.maybeOf(context)?.bump();
      await widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final a = widget.alert;
    final sev = a['severity'] as String?;
    final st = a['status'] as String? ?? 'open';
    final rule = a['rule'] as String? ?? '';
    final ruleName = app.strings.has('rules.$rule') ? app.t('rules.$rule') : titleCase(rule);
    return Panel(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 5,
            decoration: BoxDecoration(
              color: severityColor(sev),
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(Tok.rCard)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  SeverityChip(sev),
                  Tag(st, color: st == 'open' ? Tok.alert : (st == 'acknowledged' ? Tok.watch : null)),
                  Text(ruleName.toUpperCase(), style: T.mono(10.5, color: fg.muted)),
                  Text('· ${dayMonthTime(parseTs(a['created_at']))}', style: T.mono(10.5, color: fg.muted)),
                ]),
                const SizedBox(height: 8),
                if (widget.showPatient && a['patient_name'] != null)
                  InkWell(
                    onTap: () => DocScope.of(context).openPatient(context, asI(a['patient_id'])!),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: Text(a['patient_name'] as String,
                              style: T.serif(24, color: fg.text), overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.arrow_outward_rounded, size: 18, color: fg.muted),
                      ]),
                    ),
                  ),
                Text(a['message'] as String? ?? '', style: T.body(15.5, color: fg.text, height: 1.3)),
                if (st != 'closed') ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if (st == 'open')
                      DocButton(
                        label: 'Acknowledge',
                        icon: Icons.done_rounded,
                        dense: true,
                        busy: _busy == 'ack',
                        onPressed: _busy == null ? () => _act('ack') : null,
                      ),
                    DocButton(
                      label: 'Close',
                      icon: Icons.done_all_rounded,
                      dense: true,
                      tone: DocTone.ghost,
                      busy: _busy == 'close',
                      onPressed: _busy == null ? () => _act('close') : null,
                    ),
                  ]),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Foot

class _FootTab extends StatefulWidget {
  const _FootTab({required this.patientId});
  final int patientId;

  @override
  State<_FootTab> createState() => _FootTabState();
}

class _FootTabState extends State<_FootTab> {
  DateTime _day = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return DocAsync<Json>(
      key: ValueKey(isoDate(_day)),
      load: () => app.api.getMap('/api/doctor/patients/${widget.patientId}/foot', query: {'day': isoDate(_day)}),
      builder: (context, m, reload) {
        final data = FootData.fromFootMap(m);
        final feet = asM(m['feet']);
        final peak = asM(m['peak_pressure']);
        final picker = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DocButton(
            label: dayMonth(_day),
            icon: Icons.calendar_month_rounded,
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _day,
                firstDate: DateTime.now().subtract(const Duration(days: 90)),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => _day = d);
            },
          ),
          DocButton(
            label: 'Prev day',
            icon: Icons.chevron_left_rounded,
            tone: DocTone.ghost,
            dense: true,
            onPressed: () => setState(() => _day = _day.subtract(const Duration(days: 1))),
          ),
          DocButton(
            label: 'Next day',
            icon: Icons.chevron_right_rounded,
            tone: DocTone.ghost,
            dense: true,
            onPressed: isoDate(_day) == isoDate(DateTime.now())
                ? null
                : () => setState(() => _day = _day.add(const Duration(days: 1))),
          ),
          SourceTag(m['source'] as String?),
        ]);
        final map = Panel(
          child: Column(children: [
            if (data.isEmpty)
              const Padding(
                padding: EdgeInsets.all(30),
                child: EmptyState(title: 'No Insole Data That Day', icon: Icons.sensors_off_rounded),
              )
            else
              FootHeatMap(
                data: data,
                leftLabel: app.t('common.left').toUpperCase(),
                rightLabel: app.t('common.right').toUpperCase(),
              ),
            const SizedBox(height: 8),
            Text('Dot size/colour = peak pressure (p95, kPa). Rings = skin temperature. Middle column = ΔT (L − R); '
                'limit ${fmtNum(m['delta_t_threshold_c'])} °C.',
                style: T.body(13.5, color: fg.muted), textAlign: TextAlign.center),
          ]),
        );
        final kpis = Wrap(spacing: 10, runSpacing: 10, children: [
          Kpi(label: 'Max |ΔT|', value: '${fmtNum(m['max_abs_delta_t'])} °C',
              color: (asD(m['max_abs_delta_t']) ?? 0) >= (asD(m['delta_t_threshold_c']) ?? 2.2) ? Tok.alert : null,
              sub: asM(m['hottest']).isEmpty ? null : 'Warmer: ${asM(m['hottest'])['foot']} ${asM(m['hottest'])['site']}'),
          Kpi(label: 'Peak pressure', value: '${fmtNum(peak['kpa'], digits: 0)} kPa', sub: peak.isEmpty ? null : '${peak['foot']} ${peak['site']}'),
          Kpi(label: 'Steps', value: fmtInt(m['steps'])),
          Kpi(label: 'Wear', value: fmtMinutes(m['wear_minutes'], 'h', 'm')),
          for (final f in ['L', 'R'])
            Kpi(
              label: 'Forefoot share $f',
              value: asD(asM(feet[f])['forefoot_share']) == null ? '—' : pct(asD(asM(feet[f])['forefoot_share'])! * 100),
              sub: 'Humidity ${fmtNum(asM(feet[f])['humidity_pct'], digits: 0)}%',
            ),
          for (final dt in asL(m['delta_t']))
            Kpi(label: 'ΔT ${dt['site']}', value: '${fmtSigned(dt['delta_t_c'])} °C',
                color: (asD(dt['delta_t_c'])?.abs() ?? 0) >= (asD(m['delta_t_threshold_c']) ?? 2.2) ? Tok.alert : null),
        ]);
        return LayoutBuilder(builder: (context, c) {
          final side = c.maxWidth >= 980;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            picker,
            const SizedBox(height: 14),
            if (side)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 520, child: map),
                const SizedBox(width: 16),
                Expanded(child: kpis),
              ])
            else ...[
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: map),
              const SizedBox(height: 14),
              kpis,
            ],
            const SizedBox(height: 8),
            MonoLabel('LAST FRAME ${dayMonthTime(parseTs(m['last_frame']))} · LIVE ${pct((asD(m['live_fraction']) ?? 0) * 100)}', size: 10),
          ]);
        });
      },
    );
  }
}

// ---------------------------------------------------------------- Trends

class _TrendsTab extends StatefulWidget {
  const _TrendsTab({required this.patientId, required this.plan});
  final int patientId;
  final Json plan;

  @override
  State<_TrendsTab> createState() => _TrendsTabState();
}

class _TrendsTabState extends State<_TrendsTab> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return DocAsync<Json>(
      key: ValueKey(_days),
      load: () => app.api.getMap('/api/doctor/patients/${widget.patientId}/trends', query: {'days': '$_days'}),
      builder: (context, m, reload) {
        final rows = asL(m['days']);
        final days = rows.map((r) => parseTs(r['day'])).toList();
        List<double?> col(String k, [double mul = 1]) => rows.map((r) => asD(r[k]) == null ? null : asD(r[k])! * mul).toList();
        final thr = asD(widget.plan['delta_t_threshold_c']) ?? 2.2;
        return LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 900 ? 2 : 1;
          final w = (c.maxWidth - 14 * (cols - 1)) / cols;
          final charts = [
            TrendChart(
              title: 'ΔT per site (L − R, °C)',
              days: days,
              series: [
                Series('Big toe', Tok.series[0], col('dt_hallux')),
                Series('Met 1', Tok.series[1], col('dt_met1')),
                Series('Heel', Tok.series[4], col('dt_heel')),
              ],
              threshold: thr,
              thresholdLabel: 'Limit ${thr.toStringAsFixed(1)}',
            ),
            TrendChart(
              title: 'Peak pressure (kPa)',
              days: days,
              series: [Series('Peak', Tok.series[1], col('peak_pressure_kpa'))],
              threshold: asD(widget.plan['pressure_limit_kpa']),
              thresholdLabel: 'Limit',
            ),
            TrendChart(
              title: 'Forefoot load share (%)',
              days: days,
              series: [
                Series('Left', Tok.series[1], col('ff_share_L', 100)),
                Series('Right', Tok.series[0], col('ff_share_R', 100)),
              ],
            ),
            TrendChart(
              title: 'Steps',
              days: days,
              series: [Series('Steps', Tok.series[3], col('steps'))],
              format: (v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0),
            ),
            TrendChart(
              title: 'Wear (hours)',
              days: days,
              series: [Series('Wear', Tok.series[2], col('wear_minutes', 1 / 60))],
              threshold: asD(widget.plan['wear_target_hours']),
              thresholdLabel: 'Target',
            ),
            TrendChart(
              title: 'Fasting glucose (mg/dL)',
              days: days,
              series: [Series('Fasting', Tok.series[3], col('fasting_glucose'))],
              band: (asD(widget.plan['glucose_low']) ?? 70, asD(widget.plan['glucose_high']) ?? 180),
            ),
            TrendChart(
              title: 'Anomaly score (higher = more unusual)',
              days: days,
              series: [Series('Score', Tok.series[4], col('anomaly_score'))],
              format: (v) => v.toStringAsFixed(2),
            ),
            TrendChart(
              title: 'Humidity (%)',
              days: days,
              series: [
                Series('Left', Tok.series[1], col('humidity_L')),
                Series('Right', Tok.series[0], col('humidity_R')),
              ],
            ),
          ];
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in [14, 30, 60, 90])
                FilterPill(label: '$n days', selected: _days == n, onTap: () => setState(() => _days = n)),
            ]),
            const SizedBox(height: 10),
            _StatusStrip(rows: rows),
            const SizedBox(height: 14),
            Wrap(spacing: 14, runSpacing: 14, children: [for (final ch in charts) SizedBox(width: w, child: ch)]),
          ]);
        });
      },
    );
  }
}

/// One square per day coloured by that day's status.
class _StatusStrip extends StatelessWidget {
  const _StatusStrip({required this.rows});
  final List<Json> rows;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MonoLabel('Daily status', size: 10.5),
        const SizedBox(height: 8),
        Wrap(spacing: 3, runSpacing: 3, children: [
          for (final r in rows)
            Tooltip(
              message: '${r['day']} · ${r['status'] ?? 'not scored'}',
              child: Container(
                width: 14,
                height: 22,
                decoration: BoxDecoration(
                  color: r['status'] == null ? fg.line : Tok.status(r['status'] as String?),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Baseline

class _BaselineTab extends StatelessWidget {
  const _BaselineTab({required this.patientId});
  final int patientId;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return DocAsync<Json>(
      load: () => app.api.getMap('/api/doctor/patients/$patientId/baseline'),
      builder: (context, m, reload) {
        final f = asL(m['features']);
        final flagged = f.where((x) => (asD(x['z'])?.abs() ?? 0) >= 2).length;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Today against this patient\'s usual: the median of the previous 28 days, with a robust spread. '
              'Rows with |z| ≥ 2 are highlighted ($flagged of ${f.length}).',
              style: T.body(15.5, color: fg.muted)),
          const SizedBox(height: 12),
          if (f.isEmpty)
            const EmptyState(title: 'No Baseline Yet', body: 'At least 7 days of wear are needed.')
          else
            DocTable(
              columns: const ['Feature', 'Group', 'Today', 'Usual', 'Spread', 'z', 'Days'],
              flex: const [5, 2, 2, 2, 2, 4, 1],
              minWidth: 760,
              highlight: (i) => (asD(f[i]['z'])?.abs() ?? 0) >= 2,
              rows: [
                for (final x in f)
                  [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      cellText(context, x['label'] as String? ?? '', maxLines: 2),
                      MonoLabel(x['feature'] as String? ?? '', size: 9),
                    ]),
                    cellText(context, (x['group'] ?? '—').toString(), mono: true, color: fg.muted),
                    cellText(context, fmtNum(x['today'], digits: 2), mono: true, bold: true),
                    cellText(context, fmtNum(x['usual'], digits: 2), mono: true, color: fg.muted),
                    cellText(context, fmtNum(x['spread'], digits: 2), mono: true, color: fg.muted),
                    Row(children: [
                      Flexible(child: ZBar(z: asD(x['z']), width: 110)),
                      const SizedBox(width: 8),
                      cellText(context, fmtSigned(x['z']), mono: true, bold: (asD(x['z'])?.abs() ?? 0) >= 2),
                    ]),
                    cellText(context, '${x['baseline_days'] ?? 0}', mono: true, color: fg.muted),
                  ],
              ],
            ),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------- Symptoms & tests

class _SymptomsTab extends StatelessWidget {
  const _SymptomsTab({required this.d});
  final Json d;

  static const _flags = ['burning', 'redness', 'wound', 'discomfort', 'discharge', 'fever'];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final checkins = asL(d['checkins']);
    final touch = asL(d['touch_tests']);
    final glucose = asL(d['glucose']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionLabel('Daily check-ins (last ${checkins.length})'),
      if (checkins.isEmpty)
        const EmptyState(title: 'No Check-ins', icon: Icons.fact_check_outlined)
      else
        DocTable(
          columns: const ['Day', 'Reported "yes"', 'Wore insole', 'Numbness 0–10'],
          flex: const [2, 5, 2, 2],
          minWidth: 600,
          highlight: (i) => _flags.any((f) => checkins[i][f] == true),
          rows: [
            for (final c in checkins)
              [
                cellText(context, dayMonth(parseTs(c['day'])), mono: true),
                Builder(builder: (context) {
                  final yes = _flags.where((f) => c[f] == true).toList();
                  if (yes.isEmpty) return cellText(context, 'none', color: fg.muted);
                  return Wrap(spacing: 6, runSpacing: 4, children: [
                    for (final f in yes)
                      Tag(app.t('checkin.$f').length > 28 ? f : app.t('checkin.$f'),
                          color: f == 'wound' || f == 'discharge' || f == 'fever' ? Tok.alert : Tok.review),
                  ]);
                }),
                cellText(context, c['wore_insole'] == true ? 'yes' : 'no',
                    mono: true, color: c['wore_insole'] == true ? null : Tok.review),
                cellText(context, '${c['numbness_score'] ?? '—'}', mono: true),
              ],
          ],
        ),
      const SectionLabel('Touch tests (6 toe sites, patient self test)'),
      if (touch.isEmpty)
        const EmptyState(title: 'No Touch Tests', icon: Icons.touch_app_outlined)
      else
        DocTable(
          columns: const ['Day', 'Not felt', 'Sites', 'Numbness'],
          flex: const [2, 1, 6, 1],
          minWidth: 640,
          highlight: (i) => (asI(touch[i]['not_felt']) ?? 0) > 0,
          rows: [
            for (final t in touch)
              [
                cellText(context, dayMonth(parseTs(t['day'])), mono: true),
                cellText(context, '${t['not_felt']} / 6', mono: true, bold: true,
                    color: (asI(t['not_felt']) ?? 0) > 0 ? Tok.alert : null),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final e in asM(t['answers']).entries)
                    Tag('${e.key} ${e.value == true ? '✓' : '✗'}', color: e.value == true ? null : Tok.alert),
                ]),
                cellText(context, '${t['numbness_score'] ?? '—'}', mono: true),
              ],
          ],
        ),
      const SectionLabel('Blood sugar log'),
      if (glucose.isEmpty)
        EmptyState(title: app.t('trends.no_glucose'), icon: Icons.bloodtype_outlined)
      else
        DocTable(
          columns: const ['Day', 'Type', 'Value', 'Place', 'Source'],
          flex: const [2, 2, 2, 2, 2],
          minWidth: 560,
          highlight: (i) {
            final v = asD(glucose[i]['value']) ?? 0;
            return glucose[i]['unit'] == 'mg/dL' && (v > 250 || v < 70);
          },
          rows: [
            for (final g in glucose.take(15))
              [
                cellText(context, dayMonth(parseTs(g['taken_on'])), mono: true),
                cellText(context, (g['test_type'] ?? '').toString(), mono: true, color: fg.muted),
                cellText(context, '${fmtNum(g['value'], digits: g['unit'] == '%' ? 1 : 0)} ${g['unit'] ?? ''}', mono: true, bold: true),
                cellText(context, (g['place'] ?? '').toString(), mono: true, color: fg.muted),
                cellText(context, (g['source'] ?? '').toString(), mono: true, color: fg.muted),
              ],
          ],
        ),
    ]);
  }
}

// ---------------------------------------------------------------- Care plan

class _CarePlanTab extends StatefulWidget {
  const _CarePlanTab({required this.patientId, required this.plan, required this.onSaved});
  final int patientId;
  final Json plan;
  final Future<void> Function() onSaved;

  @override
  State<_CarePlanTab> createState() => _CarePlanTabState();
}

class _CarePlanTabState extends State<_CarePlanTab> {
  static const _numFields = [
    ('glucose_low', 'Glucose low', 'mg/dL'),
    ('glucose_high', 'Glucose high', 'mg/dL'),
    ('glucose_very_high', 'Glucose very high', 'mg/dL'),
    ('delta_t_threshold_c', 'ΔT alert threshold', '°C'),
    ('pressure_limit_kpa', 'Pressure limit', 'kPa'),
    ('wear_target_hours', 'Wear target', 'h / day'),
    ('touch_test_every_days', 'Touch test every', 'days'),
  ];

  late final Map<String, TextEditingController> _c = {
    for (final f in _numFields) f.$1: TextEditingController(text: _fmt(widget.plan[f.$1])),
    'massage_minutes': TextEditingController(text: _fmt(widget.plan['massage_minutes'])),
    'leg_raise_minutes': TextEditingController(text: _fmt(widget.plan['leg_raise_minutes'])),
  };
  late final _follow = TextEditingController(text: widget.plan['follow_up_instructions'] as String? ?? '');
  late bool _massage = widget.plan['massage_enabled'] == true;
  late bool _legRaise = widget.plan['leg_raise_enabled'] == true;
  bool _saving = false;

  static String _fmt(dynamic v) {
    final d = asD(v);
    if (d == null) return '';
    return d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toString();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    _follow.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    final body = <String, dynamic>{};
    for (final e in _c.entries) {
      final v = double.tryParse(e.value.text.trim());
      if (e.value.text.trim().isNotEmpty && v == null) {
        toast(context, 'Check the number in “${e.key}”.');
        return;
      }
      if (v != null) {
        body[e.key] = const {'touch_test_every_days', 'massage_minutes', 'leg_raise_minutes'}.contains(e.key) ? v.round() : v;
      }
    }
    final lo = asD(body['glucose_low']), hi = asD(body['glucose_high']), vh = asD(body['glucose_very_high']);
    if (lo != null && hi != null && vh != null && !(lo < hi && hi < vh)) {
      toast(context, 'Glucose limits must rise: low < high < very high.');
      return;
    }
    body['massage_enabled'] = _massage;
    body['leg_raise_enabled'] = _legRaise;
    body['follow_up_instructions'] = _follow.text.trim();
    setState(() => _saving = true);
    try {
      await app.api.put('/api/doctor/patients/${widget.patientId}/care-plan', body);
      if (!mounted) return;
      toast(context, 'Care plan saved and the patient re-assessed');
      DocScope.maybeOf(context)?.bump();
      await widget.onSaved();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final readOnly = app.role == 'staff';
    Widget num(String key, String label, String unit) => SizedBox(
          width: 200,
          child: TextField(
            controller: _c[key],
            enabled: !readOnly,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: T.mono(15, spacing: 0.02),
            decoration: InputDecoration(labelText: label, suffixText: unit, isDense: true),
          ),
        );
    Widget toggle(String label, bool v, ValueChanged<bool> on, String minutesKey) => Panel(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Wrap(spacing: 16, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Switch(value: v, onChanged: readOnly ? null : on),
              const SizedBox(width: 8),
              Text(label, style: T.body(16, color: fg.text, weight: FontWeight.w700)),
            ]),
            SizedBox(
              width: 160,
              child: TextField(
                controller: _c[minutesKey],
                enabled: !readOnly && v,
                keyboardType: TextInputType.number,
                style: T.mono(15, spacing: 0.02),
                decoration: const InputDecoration(labelText: 'Minutes', suffixText: 'min', isDense: true),
              ),
            ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (readOnly)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: InlineError(message: 'Clinic staff can view the care plan. Only a doctor can change it.'),
        ),
      Text('Thresholds drive the rules for this patient. Saving re-runs today\'s assessment.',
          style: T.body(15.5, color: fg.muted)),
      const SectionLabel('Thresholds'),
      Wrap(spacing: 12, runSpacing: 14, children: [for (final f in _numFields) num(f.$1, f.$2, f.$3)]),
      const SectionLabel('Home exercises (off until the doctor switches them on)'),
      toggle('Foot massage', _massage, (v) => setState(() => _massage = v), 'massage_minutes'),
      const SizedBox(height: 8),
      toggle('Leg raise', _legRaise, (v) => setState(() => _legRaise = v), 'leg_raise_minutes'),
      const SectionLabel('Follow-up instructions (shown to the patient)'),
      TextField(
        controller: _follow,
        enabled: !readOnly,
        minLines: 3,
        maxLines: 6,
        style: T.body(16),
        decoration: const InputDecoration(hintText: 'e.g. Daily foot inspection. Wear prescribed footwear when walking.'),
      ),
      const SizedBox(height: 16),
      Row(children: [
        DocButton(
          label: 'Save care plan',
          icon: Icons.save_rounded,
          tone: DocTone.primary,
          busy: _saving,
          onPressed: readOnly ? null : _save,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text('Last updated ${dayMonthTime(parseTs(widget.plan['updated_at']))}',
              style: T.mono(10.5, color: fg.muted), overflow: TextOverflow.ellipsis),
        ),
      ]),
    ]);
  }
}

// ---------------------------------------------------------------- Notes

class _NotesTab extends StatefulWidget {
  const _NotesTab({required this.patientId, required this.notes, required this.onSaved});
  final int patientId;
  final List<Json> notes;
  final Future<void> Function() onSaved;

  @override
  State<_NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<_NotesTab> {
  final _text = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    final app = context.read<AppState>();
    setState(() => _saving = true);
    try {
      await app.api.post('/api/doctor/patients/${widget.patientId}/notes', {'text': t});
      _text.clear();
      if (!mounted) return;
      toast(context, 'Note saved');
      await widget.onSaved();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final readOnly = app.role == 'staff';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Private clinical notes. Not shown to the patient.', style: T.body(15.5, color: fg.muted)),
      const SizedBox(height: 12),
      TextField(
        controller: _text,
        enabled: !readOnly,
        minLines: 3,
        maxLines: 8,
        style: T.body(16),
        decoration: InputDecoration(hintText: readOnly ? 'Only a doctor can add notes.' : 'Write a note…'),
      ),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: DocButton(
            label: 'Add note', icon: Icons.note_add_rounded, tone: DocTone.primary, busy: _saving, onPressed: readOnly ? null : _add),
      ),
      SectionLabel('Notes (${widget.notes.length})'),
      if (widget.notes.isEmpty)
        const EmptyState(title: 'No Notes Yet', icon: Icons.sticky_note_2_outlined)
      else
        for (final n in widget.notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MessageCard(
              from: 'NOTE · DR #${n['doctor_id']}',
              time: dayMonthTime(parseTs(n['created_at'])),
              body: n['text'] as String? ?? '',
            ),
          ),
    ]);
  }
}

// ---------------------------------------------------------------- Chat

class _ChatTab extends StatefulWidget {
  const _ChatTab({required this.patientId, required this.patientUserId});
  final int patientId;
  final int? patientUserId;

  @override
  State<_ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<_ChatTab> {
  final _text = TextEditingController();
  final _async = GlobalKey<DocAsyncState<List<Json>>>();
  bool _sending = false;
  bool _humanOnly = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    final app = context.read<AppState>();
    setState(() => _sending = true);
    try {
      await app.api.post('/api/doctor/patients/${widget.patientId}/chat', {'text': t});
      _text.clear();
      await _async.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final wide = isWide(context);
    return Column(children: [
      Expanded(
        child: DocAsync<List<Json>>(
          key: _async,
          load: () => app.api.getList('/api/doctor/patients/${widget.patientId}/chat'),
          builder: (context, msgs, reload) {
            final shown = _humanOnly ? msgs.where((m) => m['lane'] != 'ai').toList() : msgs;
            return ListView(
              reverse: true,
              padding: EdgeInsets.fromLTRB(wide ? 32 : 14, 14, wide ? 32 : 14, 14),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        FilterPill(label: 'All lanes', selected: !_humanOnly, onTap: () => setState(() => _humanOnly = false)),
                        FilterPill(
                            label: 'Care team lane', selected: _humanOnly, onTap: () => setState(() => _humanOnly = true)),
                        DocButton(label: 'Refresh', icon: Icons.refresh_rounded, dense: true, tone: DocTone.ghost, onPressed: reload),
                      ]),
                      const SizedBox(height: 12),
                      if (shown.isEmpty)
                        EmptyState(title: app.t('chat.empty'), icon: Icons.forum_outlined)
                      else
                        for (final m in shown) _Bubble(m: m, fromPatient: m['sender_id'] == widget.patientUserId),
                    ]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      Container(
        decoration: BoxDecoration(color: fg.surface, border: Border(top: BorderSide(color: fg.line))),
        padding: EdgeInsets.fromLTRB(wide ? 32 : 12, 10, wide ? 32 : 12, wide ? 12 : 100),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  style: T.body(16),
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'Reply to the patient (care team lane)', isDense: true),
                ),
              ),
              const SizedBox(width: 10),
              DocButton(label: 'Send', icon: Icons.send_rounded, tone: DocTone.primary, busy: _sending, onPressed: _send),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m, required this.fromPatient});
  final Json m;
  final bool fromPatient;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final lane = m['lane'] as String? ?? '';
    final who = fromPatient
        ? 'PATIENT'
        : lane == 'human'
            ? 'CARE TEAM'
            : lane == 'system'
                ? 'SYSTEM'
                : 'AI ASSISTANT';
    final mine = !fromPatient;
    final bg = fromPatient
        ? fg.surface2
        : lane == 'human'
            ? Tok.plum
            : lane == 'system'
                ? Tok.red
                : fg.surface;
    final ink = (lane == 'human' || lane == 'system') && !fromPatient ? Tok.onCard : fg.text;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.min(560, MediaQuery.sizeOf(context).width * 0.8)),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(Tok.rCard),
            border: Border.all(color: m['red_flag'] == true ? Tok.alert : fg.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$who · ${lane.toUpperCase()} LANE · ${hhmm(parseTs(m['created_at']))}${m['red_flag'] == true ? ' · RED FLAG' : ''}',
                style: T.mono(10, color: ink.withValues(alpha: 0.75))),
            const SizedBox(height: 6),
            Text(m['text'] as String? ?? '', style: T.body(15.5, color: ink, height: 1.35)),
          ]),
        ),
      ),
    );
  }
}
