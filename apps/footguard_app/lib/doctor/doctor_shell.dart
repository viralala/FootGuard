import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart';
import '../widgets/controls.dart';
import 'alerts_page.dart';
import 'appointments_page.dart';
import 'calls_page.dart';
import 'demo_page.dart';
import 'doc_kit.dart';
import 'ml_lab_page.dart';
import 'patient_detail.dart';
import 'patients_page.dart';

class _Section {
  const _Section(this.icon, this.key, this.fallback, {this.clinicianOnly = false});
  final IconData icon;
  final String key;
  final String fallback;
  final bool clinicianOnly;
}

const _sections = [
  _Section(Icons.people_alt_rounded, 'doctor.patients', 'Patients'),
  _Section(Icons.notifications_active_rounded, 'doctor.alerts', 'Alerts'),
  _Section(Icons.phone_in_talk_rounded, 'doctor.call_list', 'Call list'),
  _Section(Icons.event_rounded, 'doctor.appointments', 'Appointments'),
  _Section(Icons.science_rounded, 'doctor.ml_lab', 'ML lab', clinicianOnly: true),
  _Section(Icons.tune_rounded, 'doctor.demo', 'Demo controls'),
];

/// Care-team portal (roles doctor / staff / admin).
/// Wide (>= 900 px): a side rail + content. Narrow: pill nav (4 sections + menu) and a drawer.
/// Patient detail opens inside the content area so the navigation stays visible.
class DoctorShell extends StatefulWidget {
  const DoctorShell({super.key});

  @override
  State<DoctorShell> createState() => _DoctorShellState();
}

class _DoctorShellState extends State<DoctorShell> {
  int _index = 0;
  final _indexN = ValueNotifier<int>(0);
  final _refresh = ValueNotifier<int>(0);
  final _nav = GlobalKey<NavigatorState>();
  final _scaffold = GlobalKey<ScaffoldState>();

  @override
  void dispose() {
    _refresh.dispose();
    _indexN.dispose();
    super.dispose();
  }

  List<int> _visible(AppState app) => [
        for (var i = 0; i < _sections.length; i++)
          if (!_sections[i].clinicianOnly || app.role != 'staff') i,
      ];

  void _go(int i) {
    _nav.currentState?.popUntil((r) => r.isFirst);
    if (_scaffold.currentState?.isDrawerOpen ?? false) Navigator.of(context).pop();
    if (i != _index) setState(() => _index = _indexN.value = i);
  }

  void _openPatient(BuildContext context, int id) {
    _nav.currentState?.push(MaterialPageRoute(builder: (_) => PatientDetailPage(patientId: id)));
  }

  String _label(AppState app, int i) {
    final s = _sections[i];
    final v = app.t(s.key);
    return v == s.key ? s.fallback : v;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final wide = isWide(context);
    final visible = _visible(app);
    if (!visible.contains(_index)) _index = _indexN.value = 0;

    final pages = [
      const PatientsPage(),
      const AlertsPage(),
      const CallsPage(),
      const AppointmentsPage(),
      app.role == 'staff' ? const SizedBox() : const MlLabPage(),
      const DemoPage(),
    ];

    final content = NavigatorPopHandler(
      onPopWithResult: (_) => _nav.currentState?.maybePop(),
      child: Navigator(
        key: _nav,
        onGenerateRoute: (_) => PageRouteBuilder(
          // Routes cache their page, so the section index is read through a notifier.
          pageBuilder: (context, a, b) => ValueListenableBuilder<int>(
            valueListenable: _indexN,
            builder: (context, i, _) => IndexedStack(index: i, children: pages),
          ),
          transitionDuration: Duration.zero,
        ),
      ),
    );

    final scoped = DocScope(go: _go, openPatient: _openPatient, refresh: _refresh, child: content);

    if (wide) {
      return Scaffold(
        body: Row(children: [
          _Rail(
            index: _index,
            items: [for (final i in visible) (i, _sections[i].icon, _label(app, i))],
            onTap: _go,
          ),
          Container(width: 1, color: context.fg.line),
          Expanded(child: scoped),
        ]),
      );
    }

    // Narrow: pill nav with the four daily sections + a menu for the rest.
    const pillSections = [0, 1, 2, 3];
    final pillIndex = pillSections.contains(_index) ? _index : 4;
    return Scaffold(
      key: _scaffold,
      extendBody: true,
      drawer: Drawer(
        backgroundColor: context.fg.surface,
        child: _Rail(
          index: _index,
          items: [for (final i in visible) (i, _sections[i].icon, _label(app, i))],
          onTap: _go,
          inDrawer: true,
        ),
      ),
      body: Column(children: [
        _NarrowTopBar(onMenu: () => _scaffold.currentState?.openDrawer()),
        Expanded(child: scoped),
      ]),
      bottomNavigationBar: PillNav(
        items: [
          for (final i in pillSections) PillNavItem(_sections[i].icon, _short(app, i)),
          PillNavItem(Icons.menu_rounded, app.t('nav.more')),
        ],
        index: pillIndex,
        onTap: (i) {
          if (i == 4) {
            _scaffold.currentState?.openDrawer();
          } else {
            _go(pillSections[i]);
          }
        },
      ),
    );
  }

  String _short(AppState app, int i) {
    if (app.isDeva) return _label(app, i);
    return const ['Patients', 'Alerts', 'Calls', 'Visits'][i];
  }
}

class _NarrowTopBar extends StatelessWidget {
  const _NarrowTopBar({required this.onMenu});
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Material(
      color: fg.ink,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: fg.line))),
        child: Row(children: [
          IconButton(onPressed: onMenu, icon: const Icon(Icons.menu_rounded), tooltip: 'Menu'),
          const Expanded(child: _Wordmark(compact: true)),
          const LangPicker(compact: true),
          const SizedBox(width: 6),
          const ThemeToggle(),
          const SizedBox(width: 6),
        ]),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final size = compact ? 20.0 : 24.0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: size * 1.25,
        height: size * 1.25,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Tok.cobalt, borderRadius: BorderRadius.circular(size * 0.4)),
        child: Text('F', style: TextStyle(fontFamily: Tok.display, fontSize: size * 0.85, height: 1, color: Tok.onCard)),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text('FOOTGUARD',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: Tok.display, fontSize: size, height: 1, letterSpacing: 0.4, color: fg.text)),
      ),
    ]);
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.index, required this.items, required this.onTap, this.inDrawer = false});

  final int index;
  final List<(int, IconData, String)> items;
  final ValueChanged<int> onTap;
  final bool inDrawer;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return Container(
      width: inDrawer ? null : 248,
      color: fg.surface,
      child: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 16, 6),
            child: const Row(children: [
              Expanded(child: _Wordmark()),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 16, 18),
            child: MonoLabel('CARE TEAM PORTAL', size: 10),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (final (i, icon, label) in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Tok.rPill),
                      onTap: () => onTap(i),
                      child: AnimatedContainer(
                        duration: Tok.fast,
                        curve: Tok.easeStrong,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: i == index ? fg.text : Colors.transparent,
                          borderRadius: BorderRadius.circular(Tok.rPill),
                        ),
                        child: Row(children: [
                          Icon(icon, size: 20, color: i == index ? fg.ink : fg.muted),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(label.toUpperCase(),
                                style: T.mono(12, color: i == index ? fg.ink : fg.text), overflow: TextOverflow.ellipsis),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          Container(height: 1, color: fg.line),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.userName ?? '', style: T.body(16, color: fg.text, weight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              MonoLabel('ROLE: ${app.role ?? ''}', size: 10),
              const SizedBox(height: 10),
              Row(children: [
                const LangPicker(compact: true),
                const SizedBox(width: 8),
                const ThemeToggle(),
              ]),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: app.logout,
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10)),
                icon: Icon(Icons.logout_rounded, size: 18, color: fg.text),
                label: Text(app.t('auth.logout').toUpperCase(), style: T.mono(11.5, color: fg.text)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
