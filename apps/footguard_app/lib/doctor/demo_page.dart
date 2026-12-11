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

const _injectKinds = [
  ('hotspot', 'Hot spot', Icons.local_fire_department_rounded, 'One site runs warmer than the other foot'),
  ('forefoot_load', 'Forefoot load', Icons.compress_rounded, 'Pressure concentrates under one site'),
  ('activity_spike', 'Activity spike', Icons.directions_run_rounded, 'Many more steps than usual'),
  ('low_wear', 'Low wear', Icons.do_not_step_rounded, 'Shoes worn only briefly'),
  ('clear', 'Clear', Icons.layers_clear_rounded, 'Remove every injected change'),
];

/// Stage controls for the live demo (only works while the server runs with DEMO_MODE on).
class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  int? _pid;
  String _kind = 'hotspot';
  String _foot = 'L';
  String _site = 'met1';
  double _magnitude = 3.0;
  int _days = 2;
  String? _busy;
  Json? _result;
  String? _resultTitle;
  String? _error;

  Future<void> _run(String tag, String title, Future<Json> Function() f) async {
    setState(() {
      _busy = tag;
      _error = null;
    });
    try {
      final r = await f();
      if (!mounted) return;
      setState(() {
        _result = r;
        _resultTitle = title;
      });
      DocScope.maybeOf(context)?.bump();
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return DocAsync<Json>(
      load: () => app.api.getMap('/api/doctor/patients'),
      builder: (context, data, reload) {
        final patients = asL(data['patients']);
        if (_pid == null || !patients.any((p) => asI(p['id']) == _pid)) {
          final arjun = patients.where((p) => p['persona'] == 'arjun_stable').firstOrNull;
          _pid = asI((arjun ?? patients.firstOrNull)?['id']);
        }
        final current = patients.where((p) => asI(p['id']) == _pid).firstOrNull;
        final name = current?['name'] as String? ?? '—';

        final controls = Panel(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MonoLabel('Patient'),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in patients)
                FilterPill(
                  label: p['name'] as String? ?? '',
                  color: Tok.status(p['status'] as String?),
                  selected: asI(p['id']) == _pid,
                  onTap: () => setState(() => _pid = asI(p['id'])),
                ),
            ]),
            const SizedBox(height: 18),
            MonoLabel('Change to inject'),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in _injectKinds)
                Tooltip(
                  message: k.$4,
                  child: FilterPill(label: k.$2, selected: _kind == k.$1, onTap: () => setState(() => _kind = k.$1)),
                ),
            ]),
            const SizedBox(height: 6),
            Text(_injectKinds.firstWhere((k) => k.$1 == _kind).$4, style: T.body(14, color: fg.muted)),
            if (_kind != 'clear') ...[
              const SizedBox(height: 16),
              Wrap(spacing: 24, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  MonoLabel('Foot'),
                  const SizedBox(height: 6),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    for (final f in ['L', 'R'])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterPill(
                            label: f == 'L' ? app.t('common.left') : app.t('common.right'),
                            selected: _foot == f,
                            onTap: () => setState(() => _foot = f)),
                      ),
                  ]),
                ]),
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  MonoLabel('Site'),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final s in pressureSites)
                      FilterPill(
                        label: s,
                        selected: _site == s,
                        onTap: () => setState(() => _site = s),
                        color: tempSites.contains(s) ? Tok.series[1] : null,
                      ),
                  ]),
                ]),
              ]),
              const SizedBox(height: 4),
              MonoLabel('● = has a temperature probe (needed for a hot spot)', size: 9.5),
              const SizedBox(height: 14),
              _slider('Magnitude', _magnitude.toStringAsFixed(1), _magnitude, 0.5, 6, 11, (v) => setState(() => _magnitude = v)),
              _slider('Started days ago', '$_days', _days.toDouble(), 1, 7, 6, (v) => setState(() => _days = v.round())),
              Text('2+ days of a hot spot over the ΔT limit trips the 2-day rule (auto-referral).',
                  style: T.body(13.5, color: fg.muted)),
            ],
            const SizedBox(height: 18),
            Wrap(spacing: 10, runSpacing: 10, children: [
              DocButton(
                label: _kind == 'clear' ? 'Clear $name' : 'Inject into $name',
                icon: Icons.bolt_rounded,
                tone: DocTone.primary,
                busy: _busy == 'inject',
                onPressed: _busy == null && _pid != null
                    ? () => _run('inject', '${_injectKinds.firstWhere((k) => k.$1 == _kind).$2} → $name', () async {
                          if (_kind == 'hotspot' && !tempSites.contains(_site)) {
                            throw ApiException('A hot spot needs a temperature site: hallux, met1 or heel.');
                          }
                          return asM(await app.api.post(
                              '/api/demo/inject',
                              {
                                'patient_id': _pid,
                                'kind': _kind,
                                'foot': _foot,
                                'site': _site,
                                'magnitude': _magnitude,
                                'days': _days,
                              },
                              const Duration(seconds: 90)));
                        })
                    : null,
              ),
              DocButton(
                label: 'Tick to now',
                icon: Icons.update_rounded,
                busy: _busy == 'tick',
                onPressed: _busy == null && _pid != null
                    ? () => _run('tick', 'Tick → $name',
                        () async => asM(await app.api.post('/api/demo/tick/$_pid', {}, const Duration(seconds: 90))))
                    : null,
              ),
            ]),
          ]),
        );

        final reset = Panel(
          color: Tok.alert.withValues(alpha: 0.06),
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Reset The World', style: T.serif(28, color: fg.text)),
            const SizedBox(height: 6),
            Text('Re-seeds every simulated patient, reading, alert, chat and model from scratch. '
                'Takes about 35 seconds. Anything typed during the demo is lost.',
                style: T.body(15, color: fg.muted)),
            const SizedBox(height: 12),
            DocButton(
              label: _busy == 'reset' ? 'Re-seeding…' : 'Reset world',
              icon: Icons.restart_alt_rounded,
              tone: DocTone.danger,
              busy: _busy == 'reset',
              onPressed: _busy == null
                  ? () async {
                      final ok = await confirm(context,
                          title: 'Reset Everything?',
                          body: 'All demo data returns to the starting story. This cannot be undone.',
                          ok: 'Reset',
                          danger: true);
                      if (!ok) return;
                      await _run('reset', 'World reset', () async {
                        final r = await app.api.post('/api/demo/reset', {}, const Duration(seconds: 180));
                        return {'reset': r};
                      });
                      await reload();
                    }
                  : null,
            ),
            if (_busy == 'reset') ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(minHeight: 4),
              const SizedBox(height: 6),
              MonoLabel('Rebuilding the simulated history…', size: 10),
            ],
          ]),
        );

        return DocPage(
          eyebrow: 'Stage controls · demo mode only',
          title: 'Demo Controls',
          onRefresh: reload,
          children: [
            if (_error != null) ...[InlineError(message: _error!), const SizedBox(height: 12)],
            LayoutBuilder(builder: (context, c) {
              final side = c.maxWidth >= 1000;
              final result = _ResultCard(title: _resultTitle, r: _result, patientName: name, pid: _pid);
              if (side) {
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: Column(children: [controls, const SizedBox(height: 14), reset])),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: result),
                ]);
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                controls,
                const SizedBox(height: 14),
                result,
                const SizedBox(height: 14),
                reset,
              ]);
            }),
          ],
        );
      },
    );
  }

  Widget _slider(String label, String value, double v, double min, double max, int div, ValueChanged<double> on) {
    final fg = context.fg;
    return Row(children: [
      SizedBox(width: 130, child: MonoLabel(label, size: 10.5)),
      Expanded(child: Slider(value: v, min: min, max: max, divisions: div, onChanged: on)),
      SizedBox(width: 40, child: Text(value, style: T.mono(14, color: fg.text, spacing: 0), textAlign: TextAlign.right)),
    ]);
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.title, required this.r, required this.patientName, required this.pid});
  final String? title;
  final Json? r;
  final String patientName;
  final int? pid;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    if (r == null) {
      return const EmptyState(
        title: 'Nothing Run Yet',
        body: 'Inject a change and the rules + model re-assess the patient straight away.',
        icon: Icons.science_outlined,
      );
    }
    if (r!['reset'] != null) {
      final s = asM(r!['reset']);
      return MessageCard(
        from: 'FROM: DEMO · RESET',
        title: 'World Re-seeded',
        body: s.isEmpty ? 'Done.' : s.entries.take(8).map((e) => '${e.key}: ${e.value}').join(' · '),
        tone: CardTone.mint,
      );
    }
    final a = asM(r!['assessment']);
    final status = a['status'] as String?;
    final rules = asL(a['rule_hits']);
    final injected = asL(r!['injected']);
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MonoLabel('Result · ${title ?? ''}', size: 10.5),
        const SizedBox(height: 14),
        Center(
          child: StatusDisc(
            size: 170,
            status: status,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('PCTL', style: TextStyle(fontFamily: Tok.mono, fontSize: 10, letterSpacing: 1.2, color: Tok.onCard2)),
              Text(asD(a['anomaly_percentile']) == null ? '—' : 'P${asD(a['anomaly_percentile'])!.round()}',
                  style: T.display(40, color: Tok.onCard)),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Center(child: StatusChip(status, large: true)),
        const SizedBox(height: 14),
        if (r!['frames'] != null) MonoLabel('${r!['frames']} frames written for today', size: 10),
        if (injected.isNotEmpty) ...[
          MonoLabel('Active injections', size: 10),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in injected)
              Tag('${e['kind']} ${e['foot'] ?? ''} ${e['site'] ?? ''} ×${fmtNum(e['magnitude'])}', color: Tok.series[1]),
          ]),
          const SizedBox(height: 10),
        ],
        MonoLabel('Rule hits (${rules.length})', size: 10),
        const SizedBox(height: 6),
        if (rules.isEmpty)
          Text(app.t('insights.no_rules'), style: T.body(14.5, color: fg.muted))
        else
          for (final h in rules)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                      width: 8, height: 8, decoration: BoxDecoration(color: Tok.status(h['level'] as String?), shape: BoxShape.circle)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(h['message'] as String? ?? '', style: T.body(14.5, color: fg.text, height: 1.3))),
              ]),
            ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (pid != null)
            DocButton(
                label: 'Open $patientName',
                icon: Icons.arrow_outward_rounded,
                dense: true,
                onPressed: () => DocScope.of(context).openPatient(context, pid!)),
          DocButton(label: 'See alerts', icon: Icons.notifications_rounded, dense: true, tone: DocTone.ghost, onPressed: () => DocScope.of(context).go(1)),
        ]),
      ]),
    );
  }
}
