import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/cards.dart';
import '../widgets/controls.dart';

/// One recommendation from the approved content file, as a message card with "Why?" and read-aloud.
class RecCard extends StatefulWidget {
  const RecCard({super.key, required this.rec, this.delayMs = 0});

  final Map<String, dynamic> rec;
  final int delayMs;

  @override
  State<RecCard> createState() => _RecCardState();
}

class _RecCardState extends State<RecCard> {
  bool _why = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final r = widget.rec;
    final text = app.pick(r, 'text');
    final kind = '${r['kind']}';
    final source = '${r['source']}';
    final tone = switch (kind) {
      'urgent' => CardTone.alert,
      'review' => CardTone.violet,
      'watch' => CardTone.dark,
      'info' => CardTone.blue,
      _ => CardTone.dark,
    };
    final srcLabel = switch (source) {
      'rule' => app.t('home.from_rule'),
      'ml' => app.t('home.from_ml'),
      'care_plan' => app.t('home.from_plan'),
      _ => source.toUpperCase(),
    };
    final onColor = tone != CardTone.dark;
    final ink = onColor ? Tok.onCard : context.fg.text;
    final trigger = '${r['trigger'] ?? ''}';
    final why = app.strings.has('rules.$trigger') ? app.t('rules.$trigger') : '${r['why'] ?? ''}';
    return MessageCard(
      from: '${app.t('home.from_footguard')} · $srcLabel',
      time: kind == 'routine' ? null : kind.toUpperCase(),
      body: text,
      tone: tone,
      delayMs: widget.delayMs,
      footer: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Tok.easeStrong,
          alignment: Alignment.topCenter,
          child: _why
              ? Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: onColor ? 0.18 : 0.0),
                    border: onColor ? null : Border.all(color: context.fg.line),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(app.t('common.why').toUpperCase(), style: T.mono(11, color: ink.withValues(alpha: 0.75))),
                    const SizedBox(height: 4),
                    Text(why, style: T.body(16.5, color: ink)),
                    if (why != '${r['why']}' && (r['why'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('${r['why']}', style: T.mono(11, color: ink.withValues(alpha: 0.7), spacing: 0.02)),
                    ],
                  ]),
                )
              : const SizedBox(width: double.infinity),
        ),
        Row(children: [
          TextButton.icon(
            onPressed: () => setState(() => _why = !_why),
            style: TextButton.styleFrom(foregroundColor: ink, minimumSize: const Size(48, 44), padding: EdgeInsets.zero),
            icon: Icon(_why ? Icons.expand_less_rounded : Icons.help_outline_rounded, size: 20),
            label: Text(app.t('common.why'), style: T.body(16, weight: FontWeight.w700, color: ink)),
          ),
          const Spacer(),
          IconButton(
            tooltip: app.t('common.read_aloud'),
            color: ink,
            icon: const Icon(Icons.volume_up_rounded),
            onPressed: () => Speaker.say('$text ${_why ? why : ''}', app.lang),
          ),
        ]),
      ]),
    );
  }
}

/// Sort recommendations by urgency (urgent, review, watch, info, routine).
List<Map<String, dynamic>> sortRecs(List<Map<String, dynamic>> recs) {
  const order = {'urgent': 0, 'review': 1, 'watch': 2, 'info': 3, 'routine': 4};
  final out = [...recs];
  out.sort((a, b) => (order[a['kind']] ?? 5).compareTo(order[b['kind']] ?? 5));
  return out;
}
