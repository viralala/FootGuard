import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/controls.dart';
import '../widgets/scaffold.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _key = GlobalKey<AsyncViewState<List<Map<String, dynamic>>>>();
  List<Map<String, dynamic>> _list = [];
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  String _kind = 'in_person';
  final _reason = TextEditingController();
  bool _booking = false;
  bool _calling = false;
  bool _callbackDone = false;
  int? _cancelling;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _book() async {
    final app = context.read<AppState>();
    setState(() => _booking = true);
    try {
      final starts = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
      await app.api.post('/api/me/appointments', {
        'starts_at': starts.toIso8601String(),
        'kind': _kind,
        'reason': _reason.text.trim().isEmpty ? null : _reason.text.trim(),
      });
      _reason.clear();
      if (mounted) toast(context, app.t('appts.booked_ok'));
      await _key.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  Future<void> _cancel(int id) async {
    final app = context.read<AppState>();
    setState(() => _cancelling = id);
    try {
      await app.api.post('/api/me/appointments/$id/cancel');
      await _key.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _cancelling = null);
    }
  }

  Future<void> _callback() async {
    final app = context.read<AppState>();
    setState(() => _calling = true);
    try {
      await app.api.post('/api/me/callback');
      if (mounted) setState(() => _callbackDone = true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _calling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return FgScaffold(
      title: app.t('appts.title'),
      bottomPad: 24,
      summary: () {
        final next = _list.where((a) => a['status'] == 'requested' || a['status'] == 'booked').toList();
        return '${app.t('appts.title')}. ${next.isEmpty ? app.t('appts.none') : next.map((a) => '${dayMonthTime(parseTs(a['starts_at']))}, ${app.t('appts.${a['status']}')}').join('. ')}';
      },
      body: AsyncView<List<Map<String, dynamic>>>(
        key: _key,
        load: () => app.api.getList('/api/me/appointments'),
        onData: (d) => _list = d,
        builder: (context, list, reload) {
          final sorted = [...list]..sort((a, b) => '${b['starts_at']}'.compareTo('${a['starts_at']}'));
          return ListView(
            padding: FgScaffold.pad(40),
            children: [
              const SizedBox(height: 10),
              BigButton(
                label: app.t('appts.talk_human'),
                icon: Icons.support_agent_rounded,
                tone: BigTone.mint,
                height: 64,
                busy: _calling,
                onPressed: _callback,
              ),
              if (_callbackDone) ...[
                const SizedBox(height: 10),
                MessageCard(from: app.t('home.from_clinic'), time: 'NOW', body: app.t('appts.callback_done'), tone: CardTone.mint),
              ],
              SectionLabel(app.t('appts.title')),
              if (sorted.isEmpty) Panel(child: Text(app.t('appts.none'), style: T.body(17, color: fg.muted))),
              for (final a in sorted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(a['kind'] == 'video' ? Icons.videocam_rounded : Icons.local_hospital_rounded,
                            color: a['status'] == 'cancelled' ? fg.muted : fg.ok),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(dayMonthTime(parseTs(a['starts_at'])),
                              style: T.serif(26, color: a['status'] == 'cancelled' ? fg.muted : fg.text)),
                        ),
                        _ApptStatus('${a['status']}'),
                      ]),
                      const SizedBox(height: 4),
                      MonoLabel(
                          '${app.t(a['kind'] == 'video' ? 'appts.video' : 'appts.in_person')}${a['created_by'] == 'auto_referral' ? ' · ${app.t('appts.auto')}' : ''}',
                          size: 10.5),
                      if ('${a['reason'] ?? ''}'.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('${a['reason']}', style: T.body(15.5, color: fg.muted)),
                      ],
                      if (a['status'] == 'requested' || a['status'] == 'booked') ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _cancelling == null ? () => _cancel(asI(a['id'])!) : null,
                            style: TextButton.styleFrom(foregroundColor: fg.danger, minimumSize: const Size(48, 48)),
                            icon: _cancelling == asI(a['id'])
                                ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.event_busy_rounded),
                            label: Text(app.t('appts.cancel'), style: T.body(16, weight: FontWeight.w600, color: fg.danger)),
                          ),
                        ),
                      ],
                    ]),
                  ),
                ),
              SectionLabel(app.t('appts.book')),
              Row(children: [
                Expanded(
                  child: BigButton(
                    label: dayMonth(_date),
                    icon: Icons.calendar_month_rounded,
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 120)),
                      );
                      if (d != null) setState(() => _date = d);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BigButton(
                    label: _time.format(context),
                    icon: Icons.schedule_rounded,
                    onPressed: () async {
                      final t = await showTimePicker(context: context, initialTime: _time);
                      if (t != null) setState(() => _time = t);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                for (final k in ['in_person', 'video']) ...[
                  Expanded(
                    child: BigButton(
                      label: app.t('appts.$k'),
                      icon: k == 'video' ? Icons.videocam_rounded : Icons.local_hospital_rounded,
                      tone: _kind == k ? BigTone.primary : BigTone.secondary,
                      onPressed: () => setState(() => _kind = k),
                    ),
                  ),
                  if (k == 'in_person') const SizedBox(width: 10),
                ],
              ]),
              const SizedBox(height: 10),
              TextField(controller: _reason, style: T.body(18), decoration: InputDecoration(labelText: app.t('appts.reason'))),
              const SizedBox(height: 12),
              BigButton(
                label: app.t('appts.book'),
                icon: Icons.event_available_rounded,
                tone: BigTone.primary,
                busy: _booking,
                onPressed: _book,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ApptStatus extends StatelessWidget {
  const _ApptStatus(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = switch (status) {
      'booked' => Tok.mint,
      'requested' => Tok.watch,
      'cancelled' || 'no_show' => Tok.insufficient,
      _ => Tok.blue,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: c)),
      child: Text(app.t('appts.$status').toUpperCase(), style: T.mono(10.5, color: context.fg.isDark ? c : context.fg.text)),
    );
  }
}
