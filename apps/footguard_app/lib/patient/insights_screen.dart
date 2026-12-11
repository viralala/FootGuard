import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/scaffold.dart';
import '../widgets/status_disc.dart';
import 'help_now.dart';
import 'rec_card.dart';

/// Recommendations + insights: status, ML explanation (today vs usual, z), rules in plain words.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  Map<String, dynamic>? _d;

  String _summary(AppState app) {
    final d = _d;
    if (d == null) return app.t('insights.title');
    final rules = asL(d['rule_hits']).map((h) => _ruleText(app, h)).join(' ');
    final recs = sortRecs(asL(d['recommendations'])).map((r) => app.pick(r, 'text')).join(' ');
    return '${app.t('home.summary_status')}: ${app.t('status.${d['status']}')}. ${app.t('common.screening_note')} '
        '${app.t('insights.rules_title')}: ${rules.isEmpty ? app.t('insights.no_rules') : rules} '
        '${app.t('insights.recs_title')}: $recs';
  }

  static String _ruleText(AppState app, Map<String, dynamic> h) {
    final t = '${h['trigger']}';
    return app.strings.has('rules.$t') ? app.t('rules.$t') : '${h['message']}';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return FgScaffold(
      title: app.t('insights.title'),
      summary: () => _summary(app),
      bottomPad: 24,
      body: AsyncView<Map<String, dynamic>>(
        load: () => app.api.getMap('/api/me/recommendations', query: {'lang': app.apiLang}),
        onData: (d) => _d = d,
        builder: (context, d, reload) {
          final status = d['status'] as String?;
          final expl = asL(d['explanation']);
          final hits = asL(d['rule_hits']);
          final recs = sortRecs(asL(d['recommendations']));
          final dq = asM(d['data_quality']);
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: FgScaffold.pad(40),
              children: [
                const SizedBox(height: 10),
                Row(children: [
                  StatusDisc(size: 104, status: status, child: Icon(status == 'no_change' ? Icons.check_rounded : Icons.priority_high_rounded, size: 44, color: Tok.onCard)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      MonoLabel('${d['day'] ?? ''}'),
                      const SizedBox(height: 4),
                      Text(app.t('status.${status ?? 'insufficient_data'}').toUpperCase(), style: T.display(32, color: context.fg.text, height: 1.0)),
                      const SizedBox(height: 8),
                      StatusChip(status),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                MessageCard(from: app.t('home.from_footguard'), body: '${d['screening_note'] ?? app.t('common.screening_note')}', tone: CardTone.blue),
                if (status == 'urgent') ...[const SizedBox(height: 12), HelpNowCard(text: urgentText(app, recs))],
                SectionLabel(app.t('insights.ml_title')),
                if (expl.isEmpty)
                  Panel(child: Text(dq['ml_available'] == false && dq['ml_reason'] != null ? '${app.t('insights.no_ml')} (${dq['ml_reason']})' : app.t('insights.no_ml'), style: T.body(17, color: fg.muted)))
                else
                  for (var i = 0; i < expl.length; i++) _ExplRow(e: expl[i], delayMs: 70 * i),
                const SizedBox(height: 6),
                Wrap(spacing: 14, runSpacing: 4, children: [
                  if (d['anomaly_percentile'] != null)
                    MonoLabel('${app.t('insights.percentile')}: ${fmtNum(d['anomaly_percentile'], digits: 0)}', size: 10.5),
                  if (dq['baseline_days'] != null) MonoLabel('BASELINE: ${dq['baseline_days']} DAYS', size: 10.5),
                  if (d['model_version'] != null) MonoLabel('${app.t('insights.model')}: ${d['model_version']}', size: 10.5),
                ]),
                const SizedBox(height: 6),
                Text(app.t('insights.ml_note'), style: T.body(15.5, color: fg.muted)),
                SectionLabel(app.t('insights.rules_title')),
                if (hits.isEmpty)
                  Panel(child: Text(app.t('insights.no_rules'), style: T.body(17, color: fg.muted)))
                else
                  for (final h in hits)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Panel(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: Tok.status('${h['level']}')),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(_ruleText(app, h), style: T.body(17.5, weight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text('${h['message']}', style: T.mono(11, color: fg.muted, spacing: 0.02)),
                              const SizedBox(height: 6),
                              Row(children: [
                                StatusChip('${h['level']}'),
                                const SizedBox(width: 8),
                                if (h['source'] == 'ml') MonoLabel(app.t('home.from_ml'), size: 10) else MonoLabel(app.t('home.from_rule'), size: 10),
                              ]),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                SectionLabel(app.t('insights.recs_title')),
                for (var i = 0; i < recs.length; i++)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: RecCard(rec: recs[i], delayMs: 60 * i)),
                const SizedBox(height: 8),
                Text(app.t('common.not_a_diagnosis'), textAlign: TextAlign.center, style: T.mono(10.5, color: fg.muted)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ExplRow extends StatelessWidget {
  const _ExplRow({required this.e, this.delayMs = 0});
  final Map<String, dynamic> e;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final z = asD(e['z']) ?? 0;
    final frac = (z.abs() / 10).clamp(0.05, 1.0);
    final group = '${e['group']}';
    final digits = (asD(e['value']) ?? 0).abs() >= 100 ? 0 : 2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PopIn(
        delayMs: delayMs,
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              MonoLabel(app.strings.has('insights.group_$group') ? app.t('insights.group_$group') : group.toUpperCase(), size: 10.5),
              const Spacer(),
              Text('z ${fmtSigned(z)}', style: T.mono(13, color: z.abs() >= 3 ? fg.danger : fg.warn, weight: FontWeight.w700)),
            ]),
            const SizedBox(height: 6),
            Text('${e['label']}', style: T.body(17.5, weight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  MonoLabel(app.t('insights.today'), size: 10),
                  Text(fmtNum(e['value'], digits: digits), style: T.display(34, color: z.abs() >= 3 ? fg.danger : fg.accent)),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  MonoLabel(app.t('insights.usual'), size: 10),
                  Text(fmtNum(e['usual'], digits: digits), style: T.display(34, color: fg.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Stack(children: [
                Container(height: 6, color: fg.line),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: frac),
                  duration: const Duration(milliseconds: 900),
                  curve: Tok.easeStrong,
                  builder: (context, v, _) => FractionallySizedBox(
                    widthFactor: v,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(color: z.abs() >= 3 ? fg.danger : fg.accent, borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
