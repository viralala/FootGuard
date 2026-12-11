import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/scaffold.dart';
import 'doc_kit.dart';

/// Visits for the doctor's patients, including auto-referrals raised by the 2-day hot-spot rule.
class AppointmentsPage extends StatefulWidget {
  const AppointmentsPage({super.key});

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage> {
  String _filter = 'upcoming';

  static const _statusColor = {
    'requested': Tok.watch,
    'booked': Tok.mint,
    'done': Tok.insufficient,
    'cancelled': Tok.insufficient,
    'no_show': Tok.review,
  };

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return DocAsync<List<Json>>(
      load: () => app.api.getList('/api/doctor/appointments'),
      builder: (context, all, reload) {
        bool upcoming(Json a) => a['status'] == 'requested' || a['status'] == 'booked';
        final shown = switch (_filter) {
          'upcoming' => all.where(upcoming).toList(),
          'auto' => all.where((a) => a['created_by'] == 'auto_referral').toList(),
          'past' => all.where((a) => !upcoming(a)).toList().reversed.toList(),
          _ => all,
        };
        final requested = all.where((a) => a['status'] == 'requested').length;
        return DocPage(
          eyebrow: 'Schedule · $requested waiting for confirmation',
          title: 'Appointments',
          onRefresh: reload,
          actions: [DocButton(label: 'Refresh', icon: Icons.refresh_rounded, onPressed: reload)],
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilterPill(label: 'Upcoming', count: all.where(upcoming).length, selected: _filter == 'upcoming', onTap: () => setState(() => _filter = 'upcoming')),
              FilterPill(
                  label: 'Auto-referrals',
                  count: all.where((a) => a['created_by'] == 'auto_referral').length,
                  color: Tok.series[1],
                  selected: _filter == 'auto',
                  onTap: () => setState(() => _filter = 'auto')),
              FilterPill(label: 'Past', count: all.where((a) => !upcoming(a)).length, selected: _filter == 'past', onTap: () => setState(() => _filter = 'past')),
              FilterPill(label: 'All', count: all.length, selected: _filter == 'all', onTap: () => setState(() => _filter = 'all')),
            ]),
            const SizedBox(height: 16),
            if (shown.isEmpty)
              const EmptyState(title: 'No Appointments', body: 'Nothing with this filter.', icon: Icons.event_busy_rounded)
            else
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 1000 ? 2 : 1;
                final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final a in shown) SizedBox(width: w, child: _ApptCard(a: a, onChanged: reload, color: _statusColor[a['status']])),
                ]);
              }),
          ],
        );
      },
    );
  }
}

class _ApptCard extends StatefulWidget {
  const _ApptCard({required this.a, required this.onChanged, this.color});
  final Json a;
  final Future<void> Function() onChanged;
  final Color? color;

  @override
  State<_ApptCard> createState() => _ApptCardState();
}

class _ApptCardState extends State<_ApptCard> {
  String? _busy;

  Future<void> _patch(String tag, Json body) async {
    final app = context.read<AppState>();
    setState(() => _busy = tag);
    try {
      await app.api.patch('/api/doctor/appointments/${widget.a['id']}', body);
      if (!mounted) return;
      toast(context, 'Appointment updated');
      DocScope.maybeOf(context)?.bump();
      await widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _reschedule() async {
    final cur = parseTs(widget.a['starts_at']) ?? DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: cur.isBefore(DateTime.now()) ? DateTime.now() : cur,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 120)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(cur));
    if (t == null) return;
    final when = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    await _patch('move', {'starts_at': DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(when), 'status': 'booked'});
  }

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final a = widget.a;
    final st = a['status'] as String? ?? '';
    final open = st == 'requested' || st == 'booked';
    final when = parseTs(a['starts_at']);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 74,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(when == null ? '—' : DateFormat('d').format(when), style: T.display(48, color: fg.text)),
              MonoLabel(when == null ? '' : DateFormat('MMM · HH:mm').format(when), size: 10),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                onTap: () => DocScope.of(context).openPatient(context, asI(a['patient_id'])!),
                child: Text(a['patient_name'] as String? ?? '—',
                    style: T.serif(25, color: fg.text), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Tag(st, color: widget.color),
                Tag(a['kind'] == 'video' ? 'video' : 'in person'),
                if (a['created_by'] == 'auto_referral') Tag('auto-referral', color: Tok.series[1]),
                if (a['created_by'] == 'staff') const Tag('staff'),
              ]),
            ]),
          ),
        ]),
        if ((a['reason'] as String?)?.isNotEmpty ?? false) ...[
          const SizedBox(height: 10),
          Text(a['reason'] as String, style: T.body(15, color: fg.muted, height: 1.3)),
        ],
        if (open) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (st == 'requested')
              DocButton(
                  label: 'Confirm',
                  icon: Icons.check_rounded,
                  tone: DocTone.primary,
                  dense: true,
                  busy: _busy == 'booked',
                  onPressed: _busy == null ? () => _patch('booked', {'status': 'booked'}) : null),
            DocButton(
                label: 'Reschedule',
                icon: Icons.edit_calendar_rounded,
                dense: true,
                busy: _busy == 'move',
                onPressed: _busy == null ? _reschedule : null),
            DocButton(
                label: 'Done',
                icon: Icons.done_all_rounded,
                dense: true,
                tone: DocTone.ghost,
                busy: _busy == 'done',
                onPressed: _busy == null ? () => _patch('done', {'status': 'done'}) : null),
            DocButton(
                label: 'No-show',
                dense: true,
                tone: DocTone.ghost,
                busy: _busy == 'no_show',
                onPressed: _busy == null ? () => _patch('no_show', {'status': 'no_show'}) : null),
            DocButton(
                label: 'Cancel',
                dense: true,
                tone: DocTone.ghost,
                busy: _busy == 'cancelled',
                onPressed: _busy == null ? () => _patch('cancelled', {'status': 'cancelled'}) : null),
          ]),
        ],
        const SizedBox(height: 8),
        MonoLabel('CREATED ${dayMonthTime(parseTs(a['created_at']))}', size: 9.5),
      ]),
    );
  }
}
