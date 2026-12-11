import 'package:flutter/material.dart';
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

/// Clinic / ASHA call list plus a mock IVR call (same shape a real telephony webhook would use).
class CallsPage extends StatefulWidget {
  const CallsPage({super.key});

  @override
  State<CallsPage> createState() => _CallsPageState();
}

class _CallsPageState extends State<CallsPage> {
  int? _ivrPatient;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return DocAsync<(Json, Json)>(
      load: () async {
        final r = await Future.wait([app.api.getMap('/api/doctor/call-list'), app.api.getMap('/api/doctor/patients')]);
        return (r[0], r[1]);
      },
      builder: (context, data, reload) {
        final list = asL(data.$1['call_list']);
        final patients = asL(data.$2['patients']);
        return DocPage(
          eyebrow: 'Clinic staff · ASHA · ${list.length} to call',
          title: 'Call List',
          onRefresh: reload,
          actions: [DocButton(label: 'Refresh', icon: Icons.refresh_rounded, onPressed: reload)],
          children: [
            Text('Patients who are not wearing the shoes, not syncing, not recording sugar, asked for a call back, '
                'or were flagged by the automated phone call.',
                style: T.body(15.5, color: fg.muted)),
            const SizedBox(height: 14),
            if (list.isEmpty)
              const EmptyState(title: 'Nobody To Call', body: 'The list fills from open adherence alerts.', icon: Icons.phone_disabled_rounded)
            else
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 1000 ? 2 : 1;
                final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final e in list)
                    SizedBox(
                      width: w,
                      child: Panel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => DocScope.of(context).openPatient(context, asI(e['patient_id'])!),
                                child: Text(e['name'] as String? ?? '—',
                                    style: T.serif(26, color: fg.text), overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            Tag((e['language'] ?? '').toString()),
                          ]),
                          const SizedBox(height: 2),
                          MonoLabel(e['phone'] as String? ?? '', size: 11),
                          const SizedBox(height: 10),
                          for (final r in asL(e['reasons']))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Container(
                                      width: 6, height: 6, decoration: const BoxDecoration(color: Tok.review, shape: BoxShape.circle)),
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text(r['message'] as String? ?? '', style: T.body(15, color: fg.text, height: 1.3))),
                              ]),
                            ),
                          const SizedBox(height: 8),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            DocButton(
                                label: 'Call',
                                icon: Icons.call_rounded,
                                tone: DocTone.primary,
                                dense: true,
                                onPressed: () => callNumber(e['phone'] as String?)),
                            DocButton(
                                label: 'Run IVR call',
                                icon: Icons.dialpad_rounded,
                                dense: true,
                                onPressed: () => setState(() => _ivrPatient = asI(e['patient_id']))),
                          ]),
                        ]),
                      ),
                    ),
                ]);
              }),
            const SectionLabel('IVR simulator · automated voice call'),
            IvrSimulator(
              key: ValueKey(_ivrPatient),
              patients: patients,
              initialPatient: _ivrPatient,
              onDone: () {
                DocScope.maybeOf(context)?.bump();
              },
            ),
          ],
        );
      },
    );
  }
}

class IvrSimulator extends StatefulWidget {
  const IvrSimulator({super.key, required this.patients, this.initialPatient, this.onDone});

  final List<Json> patients;
  final int? initialPatient;
  final VoidCallback? onDone;

  @override
  State<IvrSimulator> createState() => _IvrSimulatorState();
}

class _IvrSimulatorState extends State<IvrSimulator> {
  int? _pid;
  String _lang = 'hi';
  List<Json> _steps = [];
  String? _rules;
  final Map<String, String> _answers = {};
  int _attempts = 1;
  String _reason = 'scheduled_check_in';
  bool _busy = false;
  bool _loadingScript = false;
  Json? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pid = widget.initialPatient ?? (widget.patients.isNotEmpty ? asI(widget.patients.first['id']) : null);
    _syncLang();
  }

  void _syncLang() {
    final p = widget.patients.where((x) => asI(x['id']) == _pid).firstOrNull;
    _lang = (p?['language'] as String?) ?? 'hi';
    _loadScript();
  }

  Future<void> _loadScript() async {
    final app = context.read<AppState>();
    setState(() {
      _loadingScript = true;
      _error = null;
    });
    try {
      final s = await app.api.getMap('/api/ivr/script', query: {'lang': _lang});
      if (!mounted) return;
      setState(() {
        _steps = asL(s['steps']);
        _rules = s['rules'] as String?;
        _answers.clear();
        _result = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _loadingScript = false);
    }
  }

  Future<void> _simulate() async {
    if (_pid == null) return;
    final app = context.read<AppState>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = asM(await app.api.post('/api/ivr/simulate', {
        'patient_id': _pid,
        'answers': _answers,
        'attempts': _attempts,
        'reason': _reason,
      }));
      if (!mounted) return;
      setState(() => _result = asM(r['call']));
      widget.onDone?.call();
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final outcome = _result?['outcome'] as String?;
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
            child: DropdownButtonFormField<int>(
              initialValue: _pid,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Patient', isDense: true),
              items: [
                for (final p in widget.patients)
                  DropdownMenuItem(value: asI(p['id']), child: Text('${p['name']}', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) {
                setState(() => _pid = v);
                _syncLang();
              },
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 200, maxWidth: 260),
            child: DropdownButtonFormField<String>(
              initialValue: _reason,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Reason', isDense: true),
              items: const [
                DropdownMenuItem(value: 'scheduled_check_in', child: Text('Scheduled check-in')),
                DropdownMenuItem(value: 'no_sync', child: Text('Shoes not syncing')),
                DropdownMenuItem(value: 'low_wear', child: Text('Low wear time')),
              ],
              onChanged: (v) => setState(() => _reason = v ?? _reason),
            ),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            MonoLabel('Attempts'),
            const SizedBox(width: 8),
            for (final n in [1, 2])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterPill(label: '$n', selected: _attempts == n, onTap: () => setState(() => _attempts = n)),
              ),
          ]),
          Tag('Voice: ${_lang == 'hi' ? 'Hindi' : 'English'}'),
        ]),
        const SizedBox(height: 16),
        if (_loadingScript)
          const Padding(padding: EdgeInsets.all(20), child: LoadingView())
        else
          for (var i = 0; i < _steps.length; i++) _step(i, _steps[i]),
        if (_rules != null) ...[
          const SizedBox(height: 4),
          Text(_rules!, style: T.body(14, color: fg.muted)),
        ],
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DocButton(
              label: 'Place simulated call',
              icon: Icons.phone_forwarded_rounded,
              tone: DocTone.primary,
              busy: _busy,
              onPressed: _pid == null ? null : _simulate),
          DocButton(
              label: 'Clear answers',
              tone: DocTone.ghost,
              dense: true,
              onPressed: () => setState(() {
                    _answers.clear();
                    _result = null;
                  })),
        ]),
        if (_error != null) ...[const SizedBox(height: 12), InlineError(message: _error!)],
        if (_result != null) ...[
          const SizedBox(height: 14),
          MessageCard(
            from: 'FROM: IVR · CALL #${_result!['id']}',
            time: hhmm(parseTs(_result!['created_at'])),
            title: switch (outcome) {
              'needs_human' => 'Needs A Human Call',
              'no_answer' => 'No Answer',
              'ok' => 'All Answers Fine',
              _ => titleCase(outcome ?? 'pending'),
            },
            body: 'Outcome: ${outcome ?? '—'} · answers ${_result!['answers']} · attempts ${_result!['attempts']}.'
                '${outcome == 'needs_human' ? ' The patient is now on the clinic call list.' : outcome == 'no_answer' ? ' Try again: a second unanswered attempt adds the patient to the call list.' : ''}',
            tone: outcome == 'ok' ? CardTone.mint : (outcome == 'needs_human' ? CardTone.alert : CardTone.violet),
          ),
        ],
      ]),
    );
  }

  Widget _step(int i, Json s) {
    final fg = context.fg;
    final id = s['id'] as String? ?? 'q$i';
    final a = _answers[id];
    Widget key(String digit, String label) {
      final on = a == digit;
      return InkWell(
        borderRadius: BorderRadius.circular(Tok.rCard),
        onTap: () => setState(() {
          if (on) {
            _answers.remove(id);
          } else {
            _answers[id] = digit;
          }
        }),
        child: AnimatedContainer(
          duration: Tok.fast,
          width: 74,
          height: 58,
          decoration: BoxDecoration(
            color: on ? fg.text : fg.surface2,
            borderRadius: BorderRadius.circular(Tok.rCard),
            border: Border.all(color: on ? fg.text : fg.line),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(digit, style: T.serif(26, color: on ? fg.ink : fg.text)),
            Text(label.toUpperCase(), style: T.mono(9, color: on ? fg.ink : fg.muted)),
          ]),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(spacing: 14, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${i + 1}', style: T.display(36, color: fg.accent)),
            const SizedBox(width: 12),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                MonoLabel(id, size: 10),
                Text(s['prompt'] as String? ?? '', style: T.body(15.5, color: fg.text, height: 1.3)),
              ]),
            ),
          ]),
        ),
        Row(mainAxisSize: MainAxisSize.min, children: [
          key('1', 'yes'),
          const SizedBox(width: 8),
          key('2', 'no'),
          const SizedBox(width: 10),
          Text(a == null ? 'NO ANSWER' : 'PRESSED $a', style: T.mono(10.5, color: a == null ? fg.muted : fg.text)),
        ]),
      ]),
    );
  }
}
