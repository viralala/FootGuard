import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data.dart';
import '../strings.dart';
import '../theme.dart';
import '../vision.dart';
import '../widgets.dart';

void openReport(BuildContext context, Report r, {bool asDoctor = false}) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => ReportPage(r, asDoctor: asDoctor)));

/// Opens the phone's share sheet with the photo, AI summary and data.
Future<void> share(Report r) async {
  String? path = r.image;
  if (path != null && path.startsWith('assets/')) {
    path = await sampleFile(path.split('/').last.split('.').first);
  }
  if (path != null && !await File(path).exists()) path = null;
  await SharePlus.instance.share(ShareParams(text: r.summary, files: path == null ? null : [XFile(path)]));
}

class ReportPage extends StatelessWidget {
  const ReportPage(this.report, {super.key, this.asDoctor = false});
  final Report report;
  final bool asDoctor;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final r = report;
          return Scaffold(
            appBar: AppBar(
              title: Text(asDoctor ? '${r.patient}, ${r.age}' : ''),
              actions: [IconButton(tooltip: t('share'), onPressed: () => share(r), icon: const Icon(Icons.share_outlined))],
            ),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(gap, 8, gap, gap),
                children: [
                  if (r.image != null) ...[ScanPhoto(r), const SizedBox(height: 28)],
                  Row(children: [
                    FlagDot(r.flag, size: 56),
                    const SizedBox(width: 16),
                    Expanded(child: Text(t(r.flag.key), style: title.copyWith(fontSize: 26, color: r.flag.color))),
                  ]),
                  const SizedBox(height: 16),
                  Text(r.headline, style: body.copyWith(fontSize: 20)),
                  const SizedBox(height: 6),
                  Text(t('notdx'), style: muted),
                  const SizedBox(height: 28),
                  _Details(r),
                  const SizedBox(height: 28),
                  if (asDoctor) ..._doctorActions(r) else ..._patientActions(r),
                ],
              ),
            ),
          );
        },
      );

  List<Widget> _patientActions(Report r) => [
        if (r.reply != null)
          Panel(
            color: const Color(0xFFE8EAFB),
            child: Text('${t('doctor')}: ${t(r.reply!)}', style: big),
          )
        else
          FilledButton.icon(
            onPressed: r.sent ? null : () => store.send(r),
            icon: Icon(r.sent ? Icons.check_rounded : Icons.send_rounded),
            label: Text(t(r.sent ? 'sent' : 'send')),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () => share(r), icon: const Icon(Icons.share_outlined), label: Text(t('share'))),
      ];

  List<Widget> _doctorActions(Report r) => [
        Text(t('reply'), style: big),
        const SizedBox(height: 14),
        for (final (key, icon) in [('come', Icons.local_hospital_outlined), ('again', Icons.replay_rounded), ('fine', Icons.thumb_up_outlined)]) ...[
          r.reply == key
              ? FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.done_all_rounded), label: Text(t(key)))
              : OutlinedButton.icon(onPressed: () => store.reply(r, key), icon: Icon(icon), label: Text(t(key))),
          const SizedBox(height: 12),
        ],
      ];
}

/// All the numbers, one tap away.
class _Details extends StatelessWidget {
  const _Details(this.r);
  final Report r;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      (t('ai'), '${(r.score * 100).round()}%'),
      if (r.image != null) (t('red'), '${(r.redness * 100).round()}%'),
      (t('temp'), '${r.heat.toStringAsFixed(1)} °C'),
      (t('symptoms'), r.symptoms.isEmpty ? t('none') : r.symptoms.join(', ')),
      (t('sugar'), '$sugar mg/dL'),
      (t('steps'), '$steps'),
      if (r.image != null) (t('photo'), t(r.goodPhoto ? 'good' : 'low')),
    ];
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          title: Text(t('details'), style: big.copyWith(fontSize: 19)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            for (final (name, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(name, style: muted.copyWith(fontSize: 16))),
                  Flexible(child: Text(value, style: body.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.right)),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
