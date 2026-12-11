import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import 'doc_kit.dart';

const statusOrder = ['urgent', 'review', 'watch', 'insufficient_data', 'no_change'];

/// Risk-sorted patient list (the server sorts: status, then risk group, then open alerts).
class PatientsPage extends StatefulWidget {
  const PatientsPage({super.key});

  @override
  State<PatientsPage> createState() => _PatientsPageState();
}

class _PatientsPageState extends State<PatientsPage> {
  String? _status;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return DocAsync<Json>(
      load: () => app.api.getMap('/api/doctor/patients'),
      builder: (context, data, reload) {
        final all = asL(data['patients']);
        final counts = asM(data['counts']);
        final shown = all.where((p) {
          if (_status != null && p['status'] != _status) return false;
          if (_q.isNotEmpty && !(p['name'] as String? ?? '').toLowerCase().contains(_q.toLowerCase())) return false;
          return true;
        }).toList();
        final openAlerts = all.fold<int>(0, (s, p) => s + (asI(p['open_alerts']) ?? 0));
        return DocPage(
          eyebrow: 'Care team · ${all.length} patients · $openAlerts open alerts',
          title: 'Patients By Risk',
          onRefresh: reload,
          actions: [DocButton(label: 'Refresh', icon: Icons.refresh_rounded, onPressed: reload)],
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilterPill(label: 'All', count: all.length, selected: _status == null, onTap: () => setState(() => _status = null)),
              for (final s in statusOrder)
                FilterPill(
                  label: app.t('status.$s'),
                  count: asI(counts[s]) ?? 0,
                  color: Tok.status(s),
                  selected: _status == s,
                  onTap: () => setState(() => _status = _status == s ? null : s),
                ),
            ]),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                style: T.body(16),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search by name',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (shown.isEmpty)
              EmptyState(
                title: all.isEmpty ? 'No Patients Yet' : 'Nobody Matches',
                body: all.isEmpty
                    ? 'Patients appear here once they register with your clinic code.'
                    : 'Try another status or clear the search.',
                icon: Icons.person_search_rounded,
              )
            else
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 1100 ? 3 : (c.maxWidth >= 700 ? 2 : 1);
                const gap = 14.0;
                final w = (c.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(spacing: gap, runSpacing: gap, children: [
                  for (var i = 0; i < shown.length; i++)
                    SizedBox(width: w, child: PatientCard(card: shown[i], delayMs: 40 * i)),
                ]);
              }),
          ],
        );
      },
    );
  }
}

class PatientCard extends StatelessWidget {
  const PatientCard({super.key, required this.card, this.delayMs = 0});

  final Json card;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final status = card['status'] as String?;
    final g = asM(card['last_glucose']);
    final battery = asM(card['battery']);
    final appt = card['next_appointment'] == null ? null : asM(card['next_appointment']);
    final openAlerts = asI(card['open_alerts']) ?? 0;
    final dt = asD(card['max_abs_delta_t']);
    final wear = asI(card['wear_minutes_today']) ?? 0;
    final pctl = asD(card['anomaly_percentile']);

    Widget metric(String label, String value, {Color? color, String? sub}) => SizedBox(
          width: 118,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MonoLabel(label, size: 9.5),
            const SizedBox(height: 3),
            Text(value, style: T.mono(15, color: color == null ? fg.text : legible(context, color), spacing: 0.01, weight: FontWeight.w600)),
            if (sub != null) Text(sub, style: T.mono(9.5, color: fg.muted, spacing: 0.02)),
          ]),
        );

    String bat(String f) {
      final v = asD(battery[f]);
      return v == null ? '—' : '${v.round()}%';
    }

    final lowBattery = battery.values.any((v) => (asD(v) ?? 100) < 20);

    return PopIn(
      delayMs: delayMs,
      child: Pressable(
        child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Tok.rCard),
          onTap: () => DocScope.of(context).openPatient(context, asI(card['id'])!),
          child: Ink(
            decoration: BoxDecoration(
              color: fg.surface,
              borderRadius: BorderRadius.circular(Tok.rCard),
              border: Border.all(color: fg.line),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Tok.rCard),
              child: Stack(children: [
                Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 6, color: Tok.status(status))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 18, 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(card['name'] as String? ?? '—',
                              style: T.serif(28, color: fg.text), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Text(
                            '${card['age'] ?? '—'} Y · ${card['sex'] ?? '—'} · ${card['diabetes_type'] ?? ''} · RISK GROUP ${card['risk_group'] ?? '—'}',
                            style: T.mono(10.5, color: fg.muted),
                            maxLines: 2,
                          ),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Flexible(child: StatusChip(status)),
                    ]),
                    const SizedBox(height: 12),
                    Wrap(spacing: 10, runSpacing: 12, children: [
                      metric('Anomaly pctl', pctl == null ? '—' : 'P${pctl.round()}',
                          color: (pctl ?? 0) >= 95 ? Tok.alert : null, sub: card['is_anomaly'] == true ? 'UNUSUAL' : null),
                      metric('Last glucose', g.isEmpty ? '—' : '${fmtNum(g['value'], digits: 0)} mg/dL',
                          color: (asD(g['value']) ?? 0) > 250 || (asD(g['value']) ?? 999) < 70 ? Tok.alert : null,
                          sub: g.isEmpty ? null : '${g['type']} · ${dayMonth(parseTs(g['on']))}'.toUpperCase()),
                      metric('Max ΔT', dt == null ? '—' : '${dt.toStringAsFixed(1)} °C', color: (dt ?? 0) >= 2.2 ? Tok.alert : null),
                      metric('Wear today', fmtMinutes(wear, 'h', 'm'), color: wear < 360 ? Tok.review : null),
                      metric('Battery L / R', '${bat('L')} / ${bat('R')}', color: lowBattery ? Tok.review : null),
                    ]),
                    const SizedBox(height: 12),
                    Container(height: 1, color: fg.line),
                    const SizedBox(height: 10),
                    Row(children: [
                      Icon(Icons.notifications_rounded, size: 16, color: openAlerts > 0 ? fg.danger : fg.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          openAlerts == 0
                              ? 'No open alerts'
                              : '$openAlerts open · ${card['top_alert'] ?? ''}',
                          style: T.body(14.5, color: openAlerts > 0 ? fg.text : fg.muted, height: 1.25),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      Icon(Icons.event_rounded, size: 16, color: fg.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          appt == null
                              ? 'No visit booked'
                              : '${dayMonthTime(parseTs(appt['starts_at']))} · ${appt['status']}${appt['created_by'] == 'auto_referral' ? ' · auto-referral' : ''}',
                          style: T.body(14.5, color: fg.muted, height: 1.25),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if ((asI(card['recent_patient_messages']) ?? 0) > 0)
                        Tag('${card['recent_patient_messages']} msg', color: Tok.series[0]),
                    ]),
                  ]),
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
