import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/controls.dart';
import '../widgets/foot_heat_map.dart';
import '../widgets/scaffold.dart';

/// Ipswich Touch Test: helper lightly touches 6 toes; patient (eyes closed) says yes / no.
const _steps = ['L_hallux', 'L_toe3', 'L_toe5', 'R_hallux', 'R_toe3', 'R_toe5'];

class TouchTestScreen extends StatefulWidget {
  const TouchTestScreen({super.key});

  @override
  State<TouchTestScreen> createState() => _TouchTestScreenState();
}

class _TouchTestScreenState extends State<TouchTestScreen> {
  int _i = -1; // -1 = intro
  final Map<String, bool> _answers = {};
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  String _toeName(AppState app, String key) {
    final parts = key.split('_');
    final foot = parts[0] == 'L' ? app.t('common.left') : app.t('common.right');
    final toe = switch (parts[1]) {
      'hallux' => app.t('touch_test.big_toe'),
      'toe3' => app.t('touch_test.third_toe'),
      _ => app.t('touch_test.fifth_toe'),
    };
    return '$foot · $toe';
  }

  void _answer(bool felt) {
    setState(() => _answers[_steps[_i]] = felt);
    Future.delayed(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      if (_i < _steps.length - 1) {
        setState(() => _i++);
      } else {
        _submit();
      }
    });
  }

  Future<void> _submit() async {
    final app = context.read<AppState>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await app.api.post('/api/me/touch-test', {'answers': _answers});
      if (mounted) setState(() => _result = asM(r));
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _summary(AppState app) {
    if (_result != null) {
      final fail = _result!['loss_of_protective_sensation_suspected'] == true;
      return '${app.t('touch_test.not_felt')}: ${_result!['not_felt']} / 6. '
          '${fail ? app.t('touch_test.result_fail') : app.t('touch_test.result_ok')}';
    }
    if (_i < 0) return '${app.t('touch_test.title')}. ${app.t('touch_test.intro')} ${app.t('touch_test.helper_title')}: ${app.t('touch_test.helper_steps')}';
    return '${app.t('touch_test.touch_now')}: ${_toeName(app, _steps[_i])}. ${app.t('touch_test.felt_q')}';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final current = (_i >= 0 && _i < _steps.length && _result == null) ? _steps[_i] : null;
    return FgScaffold(
      title: app.t('touch_test.title'),
      summary: () => _summary(app),
      bottomPad: 24,
      body: ListView(
        padding: FgScaffold.pad(40),
        children: [
          const SizedBox(height: 10),
          StoryProgress(count: _steps.length, index: _result != null ? _steps.length : (_i < 0 ? 0 : _i), color: fg.accent),
          const SizedBox(height: 16),
          _ToesDrawing(current: current, answers: _answers),
          const SizedBox(height: 16),
          if (_result != null)
            ..._resultView(app, fg)
          else if (_i < 0) ...[
            Text(app.t('touch_test.intro'), style: T.body(19)),
            const SizedBox(height: 14),
            MessageCard(
              from: app.t('touch_test.helper_title'),
              body: app.t('touch_test.helper_steps'),
              tone: CardTone.blue,
            ),
            const SizedBox(height: 18),
            BigButton(
              label: app.t('touch_test.start'),
              icon: Icons.touch_app_rounded,
              tone: BigTone.primary,
              height: 64,
              onPressed: () => setState(() => _i = 0),
            ),
          ] else ...[
            MonoLabel('${app.t('touch_test.touch_now')} · ${_i + 1} / ${_steps.length}'),
            const SizedBox(height: 6),
            Text(_toeName(app, _steps[_i]).toUpperCase(), style: T.display(48)),
            const SizedBox(height: 6),
            Text(app.t('touch_test.felt_q'), style: T.body(20, color: fg.muted)),
            const SizedBox(height: 16),
            if (_error != null) ...[
              MessageCard(from: app.t('home.from_server'), body: _error!, tone: CardTone.alert),
              const SizedBox(height: 10),
              BigButton(label: app.t('common.retry'), onPressed: _submit, busy: _busy),
            ] else
              Row(children: [
                Expanded(
                  child: BigButton(
                    label: app.t('common.yes'),
                    icon: Icons.check_rounded,
                    tone: BigTone.mint,
                    height: 96,
                    busy: _busy && _i == _steps.length - 1 && _answers[_steps[_i]] == true,
                    onPressed: _busy ? null : () => _answer(true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BigButton(
                    label: app.t('common.no'),
                    icon: Icons.close_rounded,
                    tone: BigTone.secondary,
                    height: 96,
                    busy: _busy && _i == _steps.length - 1 && _answers[_steps[_i]] == false,
                    onPressed: _busy ? null : () => _answer(false),
                  ),
                ),
              ]),
            const SizedBox(height: 10),
            if (_i > 0 && !_busy)
              TextButton.icon(
                onPressed: () => setState(() => _i--),
                icon: const Icon(Icons.arrow_back_rounded),
                label: Text(app.t('common.back')),
              ),
          ],
        ],
      ),
    );
  }

  List<Widget> _resultView(AppState app, FgColors fg) {
    final r = _result!;
    final notFelt = asI(r['not_felt']) ?? 0;
    final fail = r['loss_of_protective_sensation_suspected'] == true;
    final appt = asM(r['auto_appointment']);
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('$notFelt', style: T.display(110, color: fail ? fg.danger : fg.ok, height: 0.9)),
        const SizedBox(width: 8),
        Padding(padding: const EdgeInsets.only(bottom: 10), child: MonoLabel('/ 6 · ${app.t('touch_test.not_felt')}', size: 13)),
      ]),
      const SizedBox(height: 12),
      MessageCard(
        from: app.t('home.from_footguard'),
        body: fail ? app.t('touch_test.result_fail') : app.t('touch_test.result_ok'),
        tone: fail ? CardTone.violet : CardTone.mint,
      ),
      if (appt.isNotEmpty) ...[
        const SizedBox(height: 10),
        Panel(
          child: Row(children: [
            Icon(Icons.event_available_rounded, color: fg.ok),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                MonoLabel(app.t('touch_test.visit')),
                Text(dayMonthTime(parseTs(appt['starts_at'])), style: T.serif(26)),
                MonoLabel(app.t('appts.${appt['status']}'), size: 10.5),
              ]),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 10),
      Align(alignment: Alignment.centerLeft, child: StatusChip('${r['status']}', large: true)),
      const SizedBox(height: 6),
      Text(app.t('common.screening_note'), style: T.body(16, color: fg.muted)),
      const SizedBox(height: 18),
      BigButton(
          label: app.t('common.done'), icon: Icons.check_rounded, tone: BigTone.primary, onPressed: () => Navigator.of(context).pop(true)),
    ];
  }
}

class _ToesDrawing extends StatefulWidget {
  const _ToesDrawing({required this.current, required this.answers});
  final String? current;
  final Map<String, bool> answers;

  @override
  State<_ToesDrawing> createState() => _ToesDrawingState();
}

class _ToesDrawingState extends State<_ToesDrawing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final app = context.watch<AppState>();
    return AspectRatio(
      aspectRatio: 1.25,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _ToesPainter(
              fg: fg,
              current: widget.current,
              answers: widget.answers,
              t: _c.value,
              left: app.t('common.left').toUpperCase(),
              right: app.t('common.right').toUpperCase(),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToesPainter extends CustomPainter {
  _ToesPainter({required this.fg, required this.current, required this.answers, required this.t, required this.left, required this.right});
  final FgColors fg;
  final String? current;
  final Map<String, bool> answers;
  final double t;
  final String left, right;

  @override
  void paint(Canvas canvas, Size size) {
    // Show only the front 60 % of each foot, enlarged, so the toes are big.
    final sq = Size(size.width, size.width);
    final (lb, rb) = footBoxes(sq);
    for (final f in ['L', 'R']) {
      final box = f == 'L' ? lb : rb;
      final fills = <String, Color>{};
      for (final toe in ['hallux', 'toe3', 'toe5']) {
        final a = answers['${f}_$toe'];
        if (a != null) fills[toe] = a ? Tok.mint.withValues(alpha: 0.85) : Tok.alert.withValues(alpha: 0.9);
      }
      paintFootOutline(canvas, box, left: f == 'L', fg: fg, toeFill: fills);
      for (final toe in ['hallux', 'toe3', 'toe5']) {
        final key = '${f}_$toe';
        final c = toeCenter(box, toe, left: f == 'L');
        final r = toeRadius(box, toe);
        if (key == current) {
          for (final k in [0.0, 0.5]) {
            final p = (t + k) % 1.0;
            canvas.drawCircle(
              c,
              r * (1.1 + 1.6 * p),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.5
                ..color = fg.accent.withValues(alpha: 1 - p),
            );
          }
          canvas.drawCircle(c, r * 0.45, Paint()..color = fg.accent);
        } else if (!answers.containsKey(key)) {
          canvas.drawCircle(c, 3, Paint()..color = fg.muted);
        }
      }
      final tp = TextPainter(
        text: TextSpan(text: f == 'L' ? left : right, style: T.mono(11, color: fg.muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(box.center.dx - tp.width / 2, size.height - tp.height - 2));
    }
  }

  @override
  bool shouldRepaint(_ToesPainter old) => true;
}
