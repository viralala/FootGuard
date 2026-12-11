import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/controls.dart';
import '../widgets/scaffold.dart';
import 'appointments_screen.dart';
import 'glucose_screen.dart';
import 'help_now.dart';

import 'insights_screen.dart';
import 'patient_shell.dart';
import 'rec_card.dart';
import 'timers_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _key = GlobalKey<AsyncViewState<_HomeData>>();
  Map<String, dynamic>? _dash;
  ValueNotifier<int>? _refresh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = PatientScope.maybeOf(context)?.refresh;
    if (r != _refresh) {
      _refresh?.removeListener(_reload);
      _refresh = r?..addListener(_reload);
    }
  }

  @override
  void dispose() {
    _refresh?.removeListener(_reload);
    super.dispose();
  }

  void _reload() => _key.currentState?.reload();

  Future<_HomeData> _load() async {
    final app = context.read<AppState>();
    final res = await Future.wait([
      app.api.getMap('/api/me/dashboard', query: {'lang': app.apiLang}),
      app.api.getList('/api/me/alerts'),
    ]);
    return _HomeData(res[0] as Map<String, dynamic>, (res[1] as List<Map<String, dynamic>>));
  }

  String _summary(AppState app) {
    final d = _dash;
    if (d == null) return app.t('nav.home');
    final a = asM(d['assessment']);
    final recs = sortRecs(asL(a['recommendations'])).take(3).map((r) => app.pick(r, 'text')).join(' ');
    final cl = asM(d['checklist']);
    return '${app.t('home.hello')} ${d['name']}. ${app.t('home.summary_status')}: ${app.t('status.${a['status']}')}. '
        '${app.t('common.screening_note')} $recs '
        '${app.t('home.checklist')}: ${cl['done']} / ${cl['total']}.';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FgScaffold(
      title: app.t('nav.home'),
      summary: () => _summary(app),
      body: AsyncView<_HomeData>(
        key: _key,
        load: _load,
        onData: (d) => _dash = d.dash,
        builder: (context, d, reload) => RefreshIndicator(
          onRefresh: reload,
          child: _HomeBody(data: d, reload: reload),
        ),
      ),
    );
  }
}

class _HomeData {
  _HomeData(this.dash, this.alerts);
  final Map<String, dynamic> dash;
  final List<Map<String, dynamic>> alerts;
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({required this.data, required this.reload});

  final _HomeData data;
  final Future<void> Function() reload;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final scope = PatientScope.of(context);
    final d = data.dash;
    final a = asM(d['assessment']);
    final status = a['status'] as String?;
    final recs = sortRecs(asL(a['recommendations']));
    final cl = asM(d['checklist']);
    final latest = asM(d['latest']);
    final clinic = d['clinic_phone'] as String?;
    final openAlerts = data.alerts.where((x) => x['status'] == 'open').toList();
    final w = MediaQuery.sizeOf(context).width;

    void push(Widget page) async {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      reload();
    }

    return ListView(
      padding: FgScaffold.pad(120),
      children: [
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Text('${app.t('home.hello')}, ${'${d['name'] ?? ''}'.split(' ').first}'.toUpperCase(),
                style: T.display(w < 400 ? 42 : 48, color: fg.text)),
          ),
          const SizedBox(width: 8),
          MonoLabel(DateFormat('EEE d MMM').format(DateTime.now())),
        ]),
        const SizedBox(height: 22),
        PopIn(
          child: Pressable(
            child: Material(
              color: Tok.statusCard(status),
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => push(const InsightsScreen()),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(26, 24, 26, 26),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(width: 10, height: 10, decoration: const BoxDecoration(color: Tok.onCard, shape: BoxShape.circle)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(app.t('home.summary_status').toUpperCase(),
                            style: T.mono(11.5, color: Tok.onCard2), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ]),
                    const SizedBox(height: 22),
                    Text(app.t('status.${status ?? 'insufficient_data'}').toUpperCase(),
                        style: T.display(w < 400 ? 40 : 46, color: Tok.onCard, height: 1.0)),
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Tok.onCard.withValues(alpha: 0.5)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(child: Text(app.t('home.see_why'), style: T.body(16, color: Tok.onCard, weight: FontWeight.w600))),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18, color: Tok.onCard),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(app.t('common.screening_note'), textAlign: TextAlign.center, style: T.body(15.5, color: fg.muted)),
        if (status == 'urgent') ...[
          const SizedBox(height: 16),
          HelpNowCard(clinicPhone: clinic, text: urgentText(app, recs)),
        ],
        if (openAlerts.isNotEmpty) ...[
          const SizedBox(height: 16),
          MessageCard(
            from: app.t('home.from_care_team'),
            time: '${openAlerts.length}',
            body: openAlerts
                .take(3)
                .map((x) => '• ${app.strings.has('rules.${x['rule']}') ? app.t('rules.${x['rule']}') : x['message']}')
                .join('\n'),
            tone: CardTone.dark,
            footer: MonoLabel(app.t('home.open_alerts')),
            onTap: () => push(const InsightsScreen()),
          ),
        ],
        SectionLabel(app.t('home.for_you')),
        for (var i = 0; i < recs.length && i < 4; i++)
          Padding(padding: const EdgeInsets.only(bottom: 14), child: RecCard(rec: recs[i], delayMs: 80 * i)),
        if (recs.length > 4)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => push(const InsightsScreen()),
              child: Text('+${recs.length - 4} · ${app.t('home.see_why')}', style: T.body(17, weight: FontWeight.w700)),
            ),
          ),
        SectionLabel(app.t('home.checklist')),
        Panel(
          onTap: () => push(const TimersScreen()),
          child: Row(children: [
            ProgressRing(
              value: asD(cl['progress']) ?? 0,
              size: 92,
              child: Text('${cl['done'] ?? 0}/${cl['total'] ?? 0}', style: T.display(26)),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${cl['streak_days'] ?? 0}', style: T.display(52, height: 0.95)),
                MonoLabel(app.t('home.streak')),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final it in asL(cl['items']))
                    Icon(it['done'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        size: 18, color: it['done'] == true ? fg.ok : fg.muted),
                ]),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: fg.muted),
          ]),
        ),
        SectionLabel(app.t('home.latest'), trailing: SourceTag(latest['source'] as String?)),
        _LatestGrid(latest: latest, onSugar: () => push(const GlucoseScreen())),
        const SizedBox(height: 22),
        BigButton(
          label: app.t('home.checkin_btn'),
          icon: Icons.fact_check_rounded,
          tone: BigTone.primary,
          onPressed: () => scope.go(2),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: BigButton(label: app.t('home.my_shoes'), icon: Icons.directions_walk_rounded, onPressed: () => scope.go(1))),
          const SizedBox(width: 10),
          Expanded(child: BigButton(label: app.t('home.chat'), icon: Icons.forum_rounded, onPressed: () => scope.go(3))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: BigButton(
                label: app.t('home.call_clinic'),
                icon: Icons.call_rounded,
                tone: BigTone.mint,
                onPressed: clinic == null ? null : () => callNumber(clinic)),
          ),
          const SizedBox(width: 10),
          Expanded(
              child: BigButton(
                  label: app.t('home.book_short'),
                  icon: Icons.event_available_rounded,
                  onPressed: () => push(const AppointmentsScreen()))),
        ]),
        const SizedBox(height: 18),
        Text(app.t('common.not_a_diagnosis'), textAlign: TextAlign.center, style: T.mono(10.5, color: fg.muted)),
      ],
    );
  }
}

class _LatestGrid extends StatelessWidget {
  const _LatestGrid({required this.latest, required this.onSugar});
  final Map<String, dynamic> latest;
  final VoidCallback onSugar;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final g = asM(latest['glucose']);
    final dt = asD(latest['max_abs_delta_t']);
    final hot = asM(latest['hottest']);
    final pk = asM(latest['peak_pressure']);
    Widget tile(String label, String value, String unit, String sub, {Color? accent, VoidCallback? onTap}) => Panel(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MonoLabel(label, size: 10.5),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Flexible(child: Text(value, style: T.display(40, color: accent ?? fg.text), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 4),
              Padding(padding: const EdgeInsets.only(bottom: 6), child: MonoLabel(unit, size: 10.5)),
            ]),
            const SizedBox(height: 2),
            Text(sub, style: T.body(14.5, color: fg.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        );
    final hotLabel = hot.isEmpty
        ? ''
        : '${hot['foot'] == 'L' ? app.t('common.left') : app.t('common.right')} · ${app.t('sites.${hot['site']}')}';
    final pkLabel = pk.isEmpty || pk['site'] == null
        ? ''
        : '${pk['foot'] == 'L' ? app.t('common.left') : app.t('common.right')} · ${app.t('sites.${pk['site']}')}';
    final tiles = [
      tile(app.t('glucose.latest'), g.isEmpty ? '—' : fmtNum(g['value'], digits: g['unit'] == '%' ? 1 : 0),
          g.isEmpty ? '' : '${g['unit']}', g.isEmpty ? app.t('common.no_data') : '${app.t('glucose.${g['test_type']}')} · ${dayMonth(parseTs(g['taken_on']))}',
          onTap: onSugar),
      tile(app.t('home.max_dt'), dt == null ? '—' : dt.toStringAsFixed(1), '°C', hotLabel,
          accent: dt != null && dt > 2.2 ? fg.danger : null),
      tile(app.t('home.peak_pressure'), fmtNum(pk['kpa'], digits: 0), 'kPa', pkLabel),
      tile(app.t('shoes.steps'), fmtInt(latest['steps']), '', app.t('common.today')),
      tile(app.t('shoes.wear_time'), fmtNum((asD(latest['wear_minutes']) ?? 0) / 60), app.t('common.hours_short'),
          '${app.t('common.today')} · ${fmtMinutes(latest['wear_minutes'], app.t('common.hours_short'), app.t('common.minutes_short'))}'),
    ];
    return Column(children: [
      for (var i = 0; i < tiles.length; i += 2)
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < tiles.length ? 10 : 0),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: tiles[i]),
              const SizedBox(width: 10),
              Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
            ]),
          ),
        ),
    ]);
  }
}
