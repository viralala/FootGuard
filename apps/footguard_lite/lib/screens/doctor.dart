import 'package:flutter/material.dart';

import '../data.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';
import 'report.dart';

/// The care team's side: sent scans, most serious first.
class DoctorPage extends StatelessWidget {
  const DoctorPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            title: Text(t('doctor')),
            actions: [
              // Starts the demo over.
              IconButton(tooltip: 'Reset demo', onPressed: store.reset, icon: const Icon(Icons.restart_alt_rounded)),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(gap),
              children: [
                Text(t('patients'), style: title),
                const SizedBox(height: 24),
                Row(children: [
                  for (final flag in [Flag.urgent, Flag.check, Flag.ok]) ...[
                    Expanded(
                      child: Panel(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Column(children: [
                          Text('${store.inbox.where((r) => r.flag == flag).length}', style: title.copyWith(color: flag.color)),
                          const SizedBox(height: 4),
                          Icon(flag.icon, color: flag.color),
                        ]),
                      ),
                    ),
                    if (flag != Flag.ok) const SizedBox(width: 12),
                  ],
                ]),
                const SizedBox(height: 28),
                for (final r in store.inbox) ...[
                  ReportRow(r, showName: true, onTap: () => openReport(context, r, asDoctor: true)),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        ),
      );
}
