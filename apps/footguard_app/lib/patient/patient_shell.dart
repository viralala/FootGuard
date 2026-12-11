import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/controls.dart';
import '../widgets/motion.dart';
import 'chat_screen.dart';
import 'checkin_screen.dart';
import 'home_screen.dart';
import 'more_screen.dart';
import 'shoes_screen.dart';

/// Lets any patient screen switch tabs or ask the others to refresh.
class PatientScope extends InheritedWidget {
  const PatientScope({super.key, required this.index, required this.go, required this.refresh, required super.child});

  final int index;
  final ValueChanged<int> go;
  final ValueNotifier<int> refresh;

  static PatientScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PatientScope>()!;
  static PatientScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PatientScope>();

  /// Ask every screen that listens to reload (e.g. after a check-in).
  void bump() => refresh.value++;

  @override
  bool updateShouldNotify(PatientScope old) => old.index != index;
}

class PatientShell extends StatefulWidget {
  const PatientShell({super.key});

  @override
  State<PatientShell> createState() => _PatientShellState();
}

class _PatientShellState extends State<PatientShell> {
  int _index = 0;
  final _refresh = ValueNotifier<int>(0);

  @override
  void dispose() {
    _refresh.dispose();
    super.dispose();
  }

  void _go(int i) {
    Speaker.stop();
    if (i == _index) return;
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = [
      PillNavItem(Icons.home_rounded, app.t('nav.home')),
      PillNavItem(Icons.directions_walk_rounded, app.t('nav.shoes')),
      PillNavItem(Icons.fact_check_rounded, app.t('nav.checkin')),
      PillNavItem(Icons.forum_rounded, app.t('nav.chat')),
      PillNavItem(Icons.grid_view_rounded, app.t('nav.more')),
    ];
    return PatientScope(
      index: _index,
      go: _go,
      refresh: _refresh,
      child: Scaffold(
        extendBody: true,
        body: TabFade(
          index: _index,
          child: IndexedStack(
            index: _index,
            children: const [HomeScreen(), ShoesScreen(), CheckinTab(), ChatScreen(), MoreScreen()],
          ),
        ),
        bottomNavigationBar: PillNav(items: items, index: _index, onTap: _go),
      ),
    );
  }
}
