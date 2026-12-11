import 'package:flutter/material.dart';

import '../data.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';
import 'doctor.dart';
import 'feet.dart';
import 'report.dart';
import 'scan.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  var tab = 0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => Scaffold(
          body: SafeArea(
            child: switch (tab) {
              0 => Home(onFeet: () => setState(() => tab = 1)),
              1 => const FeetPage(),
              _ => const ReportsPage(),
            },
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: t('home')),
              NavigationDestination(icon: const Icon(Icons.sensors_rounded), label: t('feet')),
              NavigationDestination(icon: const Icon(Icons.assignment_outlined), selectedIcon: const Icon(Icons.assignment_rounded), label: t('reports')),
            ],
          ),
        ),
      );
}

class Home extends StatelessWidget {
  const Home({super.key, required this.onFeet});
  final VoidCallback onFeet;

  @override
  Widget build(BuildContext context) {
    final last = store.mine.firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(gap),
      children: [
        Row(children: [
          Expanded(child: Text('${t('hi')},\n${me.split(' ').first}', style: title)),
          TextButton(onPressed: store.nextLanguage, child: Text(languageNames[language], style: big.copyWith(color: brand))),
          IconButton.filledTonal(
            tooltip: t('doctor'),
            iconSize: 26,
            padding: const EdgeInsets.all(12),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DoctorPage())),
            icon: const Icon(Icons.medical_services_outlined),
          ),
        ]),
        const SizedBox(height: 40),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 44, horizontal: gap),
          onTap: last == null ? null : () => openReport(context, last),
          child: Column(children: [
            last == null
                ? const CircleAvatar(radius: 56, backgroundColor: paper, child: Icon(Icons.photo_camera_outlined, size: 52, color: soft))
                : FlagDot(last.flag, size: 112),
            const SizedBox(height: 24),
            Text(last == null ? t('noScan') : t(last.flag.key), style: title.copyWith(fontSize: 26), textAlign: TextAlign.center),
            if (last?.reply != null) ...[
              const SizedBox(height: 8),
              Text('${t('doctor')}: ${t(last!.reply!)}', style: body, textAlign: TextAlign.center),
            ],
          ]),
        ),
        if (heatGap >= 2.2) ...[
          const SizedBox(height: 16),
          Panel(
            onTap: onFeet,
            child: Row(children: [
              const Icon(Icons.thermostat_rounded, color: amber, size: 34),
              const SizedBox(width: 16),
              Expanded(child: Text(t('heat'), style: body)),
              const Icon(Icons.chevron_right_rounded, color: soft),
            ]),
          ),
        ],
        const SizedBox(height: 32),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(76)),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ScanPage())),
          icon: const Icon(Icons.photo_camera_rounded, size: 28),
          label: Text(t('scan')),
        ),
      ],
    );
  }
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mine = store.mine;
    return ListView(
      padding: const EdgeInsets.all(gap),
      children: [
        Text(t('reports'), style: title),
        const SizedBox(height: 32),
        if (mine.isEmpty) ...[
          const SizedBox(height: 80),
          const Icon(Icons.assignment_outlined, size: 72, color: soft),
          const SizedBox(height: 16),
          Text(t('empty'), style: muted, textAlign: TextAlign.center),
        ],
        for (final r in mine) ...[
          ReportRow(r, onTap: () => openReport(context, r)),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}
