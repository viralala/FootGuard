import 'dart:async';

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

/// Therapy timers (only when the doctor enabled them in the care plan) + today's checklist.
class TimersScreen extends StatefulWidget {
  const TimersScreen({super.key});

  @override
  State<TimersScreen> createState() => _TimersScreenState();
}

class _TimersData {
  _TimersData(this.plan, this.checklist);
  final Map<String, dynamic> plan;
  Map<String, dynamic> checklist;
}

class _TimersScreenState extends State<TimersScreen> {
  _TimersData? _d;
  final Set<String> _busy = {};

  Future<_TimersData> _load() async {
    final app = context.read<AppState>();
    final r = await Future.wait([app.api.getMap('/api/me/profile'), app.api.getMap('/api/me/dashboard')]);
    return _TimersData(asM(r[0]['care_plan']), asM(r[1]['checklist']));
  }

  Future<void> _done(String task, {int? minutes}) async {
    final app = context.read<AppState>();
    setState(() => _busy.add(task));
    try {
      final cl = asM(await app.api.post('/api/me/tasks/$task/done', {'minutes': minutes}));
      if (!mounted) return;
      setState(() => _d?.checklist = cl);
      toast(context, app.t('timers.finished'));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy.remove(task));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return FgScaffold(
      title: app.t('timers.title'),
      bottomPad: 24,
      summary: () {
        final cl = _d?.checklist ?? {};
        final pending = asL(cl['items']).where((i) => i['done'] != true).map((i) => app.t('tasks.${i['task']}')).join(', ');
        return '${app.t('home.checklist')}: ${cl['done'] ?? 0} / ${cl['total'] ?? 0}. $pending';
      },
      body: AsyncView<_TimersData>(
        load: _load,
        onData: (d) => _d = d,
        builder: (context, d, reload) {
          final plan = d.plan;
          final items = asL(d.checklist['items']);
          bool isDone(String t) => items.any((i) => i['task'] == t && i['done'] == true);
          final timers = [
            if (plan['massage_enabled'] == true) ('foot_massage', asI(plan['massage_minutes']) ?? 30),
            if (plan['leg_raise_enabled'] == true) ('leg_raise', asI(plan['leg_raise_minutes']) ?? 15),
          ];
          return ListView(
            padding: FgScaffold.pad(40),
            children: [
              const SizedBox(height: 8),
              if (timers.isEmpty)
                MessageCard(from: app.t('home.from_doctor'), body: app.t('timers.off'))
              else
                for (final t in timers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _TimerCard(
                      task: t.$1,
                      minutes: t.$2,
                      done: isDone(t.$1),
                      busy: _busy.contains(t.$1),
                      onDone: (m) => _done(t.$1, minutes: m),
                    ),
                  ),
              if ('${plan['follow_up_instructions'] ?? ''}'.isNotEmpty) ...[
                const SizedBox(height: 4),
                MessageCard(from: '${app.t('home.from_prefix')} ${app.t('settings.my_doctor')}', body: '${plan['follow_up_instructions']}', tone: CardTone.mint),
              ],
              SectionLabel(app.t('home.checklist'),
                  trailing: MonoLabel('${d.checklist['done'] ?? 0}/${d.checklist['total'] ?? 0} ${app.t('home.tasks_done')}')),
              for (final it in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    onTap: it['done'] == true || _busy.contains(it['task'])
                        ? null
                        : () => _done('${it['task']}', minutes: asI(it['minutes'])),
                    child: Row(children: [
                      SizedBox(
                        width: 44,
                        height: 52,
                        child: _busy.contains(it['task'])
                            ? const Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4)))
                            : Icon(it['done'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                color: it['done'] == true ? fg.ok : fg.muted, size: 28),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Text(app.t('tasks.${it['task']}'), style: T.body(18.5, weight: FontWeight.w700))),
                      if (it['minutes'] != null) MonoLabel('${it['minutes']} ${app.t('common.minutes_short')}'),
                    ]),
                  ),
                ),
              const SizedBox(height: 6),
              MonoLabel(app.t('timers.doctor_set'), size: 10.5),
            ],
          );
        },
      ),
    );
  }
}

class _TimerCard extends StatefulWidget {
  const _TimerCard({required this.task, required this.minutes, required this.done, required this.busy, required this.onDone});
  final String task;
  final int minutes;
  final bool done;
  final bool busy;
  final ValueChanged<int> onDone;

  @override
  State<_TimerCard> createState() => _TimerCardState();
}

class _TimerCardState extends State<_TimerCard> {
  late int _left = widget.minutes * 60;
  Timer? _t;

  bool get _running => _t != null;

  void _start() {
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) {
        _pause();
        widget.onDone(widget.minutes);
        Speaker.say(context.read<AppState>().t('timers.finished'), context.read<AppState>().lang);
      }
    });
    setState(() {});
  }

  void _pause() {
    _t?.cancel();
    _t = null;
    if (mounted) setState(() {});
  }

  void _reset() {
    _pause();
    setState(() => _left = widget.minutes * 60);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final total = widget.minutes * 60;
    final mm = (_left ~/ 60).toString().padLeft(2, '0');
    final ss = (_left % 60).toString().padLeft(2, '0');
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(app.t('tasks.${widget.task}'), style: T.serif(30))),
          if (widget.done) Icon(Icons.check_circle_rounded, color: context.fg.ok, size: 28),
        ]),
        Align(alignment: Alignment.centerLeft, child: MonoLabel('${widget.minutes} ${app.t('common.minutes_short')} · ${app.t('timers.doctor_set')}', size: 10.5)),
        const SizedBox(height: 14),
        ProgressRing(
          value: 1 - _left / total,
          size: 190,
          stroke: 12,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$mm:$ss', style: T.mono(38, spacing: 0, weight: FontWeight.w600)),
            MonoLabel(_running ? 'RUNNING' : (widget.done ? app.t('common.done') : ''), size: 10),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: BigButton(
              label: _running ? app.t('timers.pause') : app.t('timers.start'),
              icon: _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
              tone: BigTone.primary,
              onPressed: _running ? _pause : _start,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: BigButton(label: app.t('timers.reset'), icon: Icons.replay_rounded, onPressed: _reset)),
        ]),
        const SizedBox(height: 10),
        BigButton(
          label: app.t('timers.mark_done'),
          icon: Icons.check_rounded,
          tone: BigTone.mint,
          busy: widget.busy,
          onPressed: widget.done ? null : () => widget.onDone(((total - _left) / 60).ceil().clamp(1, widget.minutes)),
        ),
      ]),
    );
  }
}
