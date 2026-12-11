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
import 'help_now.dart';

/// PRD first question: latest blood sugar (date, place, test type, value) -> band + urgent card.
class GlucoseScreen extends StatefulWidget {
  const GlucoseScreen({super.key, this.firstQuestion = false, this.onDone});

  final bool firstQuestion;
  final VoidCallback? onDone;

  @override
  State<GlucoseScreen> createState() => _GlucoseScreenState();
}

class _GlucoseScreenState extends State<GlucoseScreen> {
  DateTime _date = DateTime.now();
  String _place = 'home';
  String _type = 'fasting';
  final _value = TextEditingController();
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _finish() {
    if (widget.onDone != null) {
      widget.onDone!();
    } else {
      Navigator.of(context).maybePop(true);
    }
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    final v = double.tryParse(_value.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) {
      setState(() => _error = app.t('glucose.invalid'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await app.api.post('/api/me/glucose',
          {'taken_on': isoDate(_date), 'place': _place, 'test_type': _type, 'value': v});
      if (mounted) setState(() => _result = asM(r));
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final unit = _type == 'hba1c' ? '%' : 'mg/dL';

    Widget chips(String label, List<String> values, String current, ValueChanged<String> onPick) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MonoLabel(label),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final v in values)
                ChoiceChip(
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(app.t('glucose.$v'), style: T.body(17)),
                  ),
                  selected: current == v,
                  onSelected: (_) => onPick(v),
                  selectedColor: fg.text,
                  labelStyle: TextStyle(color: current == v ? fg.ink : fg.text),
                  showCheckmark: false,
                  side: BorderSide(color: fg.line),
                  backgroundColor: fg.surface,
                ),
            ]),
            const SizedBox(height: 18),
          ],
        );

    final result = _result;
    String summary() {
      if (result != null) {
        return '${app.t('glucose.result')}: ${result['reading']?['value']} $unit, ${app.t('glucose.${result['band']}')}.'
            '${result['urgent'] == true ? ' ${app.t('common.get_help_now')}. ${asM(result['urgent_card'])['text'] ?? ''}' : ''}';
      }
      return '${app.t('glucose.title')}. ${app.t('glucose.subtitle')}';
    }

    return FgScaffold(
      title: app.t('glucose.title'),
      summary: summary,
      showBack: !widget.firstQuestion,
      bottomPad: 24,
      body: ListView(
        padding: FgScaffold.pad(40),
        children: result == null
            ? [
                const SizedBox(height: 8),
                Text(app.t('glucose.subtitle'), style: T.body(19, color: fg.muted)),
                const SizedBox(height: 20),
                MonoLabel(app.t('glucose.date')),
                const SizedBox(height: 8),
                BigButton(label: dayMonth(_date), icon: Icons.calendar_month_rounded, onPressed: _pickDate),
                const SizedBox(height: 18),
                chips(app.t('glucose.place'), const ['home', 'lab', 'clinic', 'hospital'], _place,
                    (v) => setState(() => _place = v)),
                chips(app.t('glucose.type'), const ['fasting', 'pp', 'random', 'hba1c'], _type,
                    (v) => setState(() => _type = v)),
                MonoLabel(app.t('glucose.value')),
                const SizedBox(height: 8),
                TextField(
                  controller: _value,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: T.display(52),
                  decoration: InputDecoration(
                    suffixText: unit,
                    suffixStyle: T.mono(14, color: fg.muted),
                    hintText: _type == 'hba1c' ? '7.1' : '140',
                  ),
                  onSubmitted: (_) => _save(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  MessageCard(from: app.t('home.from_footguard'), body: _error!, tone: CardTone.alert),
                ],
                const SizedBox(height: 20),
                BigButton(
                    label: app.t('glucose.save'),
                    icon: Icons.check_rounded,
                    tone: BigTone.primary,
                    busy: _busy,
                    onPressed: _save),
                if (widget.firstQuestion) ...[
                  const SizedBox(height: 10),
                  BigButton(label: app.t('glucose.skip'), onPressed: _finish),
                ],
              ]
            : _resultView(app, fg, result, unit),
      ),
    );
  }

  List<Widget> _resultView(AppState app, FgColors fg, Map<String, dynamic> r, String unit) {
    final band = '${r['band']}';
    final color = band == 'in_range' ? Tok.noChange : (band == 'low' ? Tok.cobalt : Tok.review);
    final reading = asM(r['reading']);
    final urgent = r['urgent'] == true;
    final card = asM(r['urgent_card']);
    return [
      const SizedBox(height: 12),
      MonoLabel(app.t('glucose.result')),
      const SizedBox(height: 12),
      PopIn(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Tok.rCard),
            color: color.withValues(alpha: 0.12),
            border: Border.all(color: color),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(fmtNum(reading['value'], digits: unit == '%' ? 1 : 0), style: T.display(88)),
              const SizedBox(width: 8),
              Padding(padding: const EdgeInsets.only(bottom: 12), child: MonoLabel(unit, size: 14)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Text(app.t('glucose.$band'), style: T.body(22, weight: FontWeight.w700)),
            ]),
            const SizedBox(height: 6),
            MonoLabel('${app.t('glucose.${reading['test_type']}')} · ${reading['taken_on']} · ${reading['place']}'),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      if (urgent) HelpNowCard(title: '${card['title'] ?? app.t('common.get_help_now')}', text: '${card['text'] ?? ''}', clinicPhone: card['clinic_phone'] as String?),
      const SizedBox(height: 10),
      Align(alignment: Alignment.centerLeft, child: StatusChip('${r['status']}', large: true)),
      const SizedBox(height: 6),
      Text(app.t('common.screening_note'), style: T.body(16, color: fg.muted)),
      const SizedBox(height: 20),
      BigButton(label: app.t('common.continue'), icon: Icons.arrow_forward_rounded, tone: BigTone.primary, onPressed: _finish),
    ];
  }
}
