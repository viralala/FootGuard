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
import '../widgets/status_disc.dart';
import 'help_now.dart';
import 'patient_shell.dart';
import 'rec_card.dart';

const checkinQuestions = ['burning', 'redness', 'wound', 'discomfort', 'wore_insole', 'discharge', 'fever'];

/// Tab: today's check-in state + start button.
class CheckinTab extends StatefulWidget {
  const CheckinTab({super.key});

  @override
  State<CheckinTab> createState() => _CheckinTabState();
}

class _CheckinTabState extends State<CheckinTab> {
  final _key = GlobalKey<AsyncViewState<Map<String, dynamic>?>>();

  Future<void> _start() async {
    final scope = PatientScope.of(context);
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CheckinFlow()));
    _key.currentState?.reload();
    if (done == true) scope.bump();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return FgScaffold(
      title: app.t('checkin.title'),
      summary: () => '${app.t('checkin.title')}. ${app.t('checkin.intro')}',
      body: AsyncView<Map<String, dynamic>?>(
        key: _key,
        load: () async {
          final r = await app.api.get('/api/me/checkin/today');
          return r is Map ? r.cast<String, dynamic>() : null;
        },
        builder: (context, today, reload) {
          final done = today != null;
          return ListView(
            padding: FgScaffold.pad(120),
            children: [
              const SizedBox(height: 20),
              Center(
                child: StatusDisc(
                  size: 200,
                  color: done ? Tok.green : Tok.cobalt,
                  child: Icon(done ? Icons.check_rounded : Icons.fact_check_outlined, size: 64, color: Tok.onCard),
                ),
              ),
              const SizedBox(height: 16),
              Text((done ? app.t('checkin.done_today') : app.t('checkin.title')).toUpperCase(),
                  textAlign: TextAlign.center, style: T.display(44, color: fg.text)),
              const SizedBox(height: 8),
              Text(app.t('checkin.intro'), textAlign: TextAlign.center, style: T.body(18, color: fg.muted)),
              const SizedBox(height: 24),
              if (done) ...[
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final q in checkinQuestions)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          Expanded(child: Text(app.t('checkin.$q'), style: T.body(16))),
                          const SizedBox(width: 8),
                          Text(today[q] == true ? app.t('common.yes') : app.t('common.no'),
                              style: T.mono(13,
                                  color: (today[q] == true) != (q == 'wore_insole') ? fg.warn : fg.muted,
                                  weight: FontWeight.w700)),
                        ]),
                      ),
                    if (today['numbness_score'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [
                          Expanded(child: Text(app.t('checkin.numbness'), style: T.body(16))),
                          Text('${today['numbness_score']}/10', style: T.mono(13, weight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
              ],
              BigButton(
                label: done ? app.t('checkin.again') : app.t('checkin.start'),
                icon: Icons.play_arrow_rounded,
                tone: done ? BigTone.secondary : BigTone.primary,
                height: 64,
                onPressed: _start,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One question per page, story progress, huge Yes / No, numbness slider, then the result.
class CheckinFlow extends StatefulWidget {
  const CheckinFlow({super.key});

  @override
  State<CheckinFlow> createState() => _CheckinFlowState();
}

class _CheckinFlowState extends State<CheckinFlow> {
  int _i = 0;
  final Map<String, bool> _answers = {};
  double _numb = 0;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  int get _total => checkinQuestions.length + 1;

  void _answer(bool v) {
    setState(() => _answers[checkinQuestions[_i]] = v);
    Future.delayed(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _i++);
    });
  }

  Future<void> _submit() async {
    final app = context.read<AppState>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = asM(await app.api.post('/api/me/checkin', {
        for (final q in checkinQuestions) q: _answers[q] ?? (q == 'wore_insole'),
        'numbness_score': _numb.round(),
      }));
      if (!mounted) return;
      setState(() => _result = r);
      if (r['get_help_now'] == true) {
        Navigator.of(context).push(MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => GetHelpNowScreen(
              clinicPhone: r['clinic_phone'] as String?,
              text: urgentText(app, asL(asM(r['assessment'])['recommendations']))),
        ));
      }
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _summary(AppState app) {
    final r = _result;
    if (r != null) {
      final a = asM(r['assessment']);
      return '${app.t('checkin.result')} ${app.t('status.${a['status']}')}. ${app.t('common.screening_note')} '
          '${sortRecs(asL(a['recommendations'])).take(2).map((x) => app.pick(x, 'text')).join(' ')}';
    }
    if (_i < checkinQuestions.length) return app.t('checkin.${checkinQuestions[_i]}');
    return app.t('checkin.numbness');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return PopScope(
      canPop: _i == 0 || _result != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _i > 0) setState(() => _i--);
      },
      child: FgScaffold(
        title: app.t('checkin.title'),
        summary: () => _summary(app),
        bottomPad: 24,
        body: _result != null ? _resultView(app) : _questionView(app),
      ),
    );
  }

  Widget _questionView(AppState app) {
    final fg = context.fg;
    final isSlider = _i >= checkinQuestions.length;
    final q = isSlider ? null : checkinQuestions[_i];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        StoryProgress(count: _total, index: _i, color: fg.accent),
        const SizedBox(height: 14),
        Row(children: [
          MonoLabel('${app.t('checkin.question')} ${_i + 1} / $_total'),
          const Spacer(),
          if (_i > 0)
            TextButton.icon(
              onPressed: () => setState(() => _i--),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text(app.t('common.back')),
              style: TextButton.styleFrom(foregroundColor: fg.muted, minimumSize: const Size(48, 44)),
            ),
        ]),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Tok.easeStrong,
            switchOutCurve: Tok.easeStrong,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(a), child: child),
            ),
            child: KeyedSubtree(
              key: ValueKey(_i),
              child: isSlider ? _slider(app) : _yesNo(app, q!),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _yesNo(AppState app, String q) {
    final fg = context.fg;
    final cur = _answers[q];
    Widget big(bool v) {
      final sel = cur == v;
      return Expanded(
        child: Material(
          color: sel ? (v ? Tok.green : fg.text) : fg.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Tok.rCard + 6), side: BorderSide(color: sel ? Colors.transparent : fg.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _answer(v),
            child: SizedBox(
              height: 150,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(v ? Icons.check_rounded : Icons.close_rounded, size: 44, color: sel ? (v ? Tok.onCard : fg.ink) : fg.text),
                const SizedBox(height: 6),
                Text(v ? app.t('common.yes') : app.t('common.no'),
                    style: T.display(44, color: sel ? (v ? Tok.onCard : fg.ink) : fg.text)),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Spacer(),
      Text(app.t('checkin.$q'), style: T.serif(38, color: fg.text, height: 1.12)),
      const SizedBox(height: 14),
      Align(alignment: Alignment.centerLeft, child: SpeakButton(summary: () => app.t('checkin.$q'), compact: false)),
      const Spacer(),
      Row(children: [big(true), const SizedBox(width: 12), big(false)]),
      const SizedBox(height: 8),
    ]);
  }

  Widget _slider(AppState app) {
    final fg = context.fg;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Spacer(),
      Text(app.t('checkin.numbness'), style: T.serif(34, color: fg.text, height: 1.12)),
      const SizedBox(height: 20),
      Center(child: Text('${_numb.round()}', style: T.display(120, color: _numb >= 7 ? fg.danger : (_numb >= 4 ? fg.warn : fg.accent)))),
      Slider(value: _numb, min: 0, max: 10, divisions: 10, label: '${_numb.round()}', onChanged: (v) => setState(() => _numb = v)),
      Row(children: [MonoLabel(app.t('checkin.none')), const Spacer(), MonoLabel(app.t('checkin.severe'))]),
      const Spacer(),
      if (_error != null) ...[
        MessageCard(from: app.t('home.from_server'), body: _error!, tone: CardTone.alert),
        const SizedBox(height: 10),
      ],
      BigButton(
        label: app.t('checkin.submit'),
        icon: Icons.send_rounded,
        tone: BigTone.primary,
        height: 64,
        busy: _busy,
        onPressed: _submit,
      ),
      const SizedBox(height: 8),
    ]);
  }

  Widget _resultView(AppState app) {
    final fg = context.fg;
    final r = _result!;
    final a = asM(r['assessment']);
    final status = a['status'] as String?;
    final recs = sortRecs(asL(a['recommendations']));
    return ListView(
      padding: FgScaffold.pad(40),
      children: [
        const SizedBox(height: 8),
        StoryProgress(count: _total, index: _total, color: fg.accent),
        const SizedBox(height: 20),
        Center(
          child: StatusDisc(
            size: 220,
            status: status,
            child: SizedBox(
              width: 140,
              child: Text(app.t('status.${status ?? 'insufficient_data'}').toUpperCase(),
                  textAlign: TextAlign.center, style: T.display(24, color: Tok.onCard, height: 1.05)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(app.t('checkin.result'), textAlign: TextAlign.center, style: T.serif(30, color: fg.text)),
        const SizedBox(height: 8),
        Center(child: StatusChip(status, large: true)),
        const SizedBox(height: 6),
        Text(app.t('common.screening_note'), textAlign: TextAlign.center, style: T.body(16, color: fg.muted)),
        const SizedBox(height: 16),
        if (r['get_help_now'] == true) ...[
          HelpNowCard(clinicPhone: r['clinic_phone'] as String?, text: urgentText(app, recs)),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < recs.length && i < 4; i++)
          Padding(padding: const EdgeInsets.only(bottom: 14), child: RecCard(rec: recs[i], delayMs: 100 * i)),
        const SizedBox(height: 10),
        BigButton(
          label: app.t('common.done'),
          icon: Icons.check_rounded,
          tone: BigTone.primary,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
