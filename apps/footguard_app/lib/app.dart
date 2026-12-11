import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'doctor/doctor_shell.dart';
import 'patient/patient_gate.dart';
import 'patient/welcome_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'widgets/chips.dart';

class FootGuardApp extends StatelessWidget {
  const FootGuardApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: state,
      child: Consumer<AppState>(
        builder: (context, app, _) => MaterialApp(
          title: 'FootGuard 360 AI',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: app.themeMode,
          // The demo ribbon sits above every route, always visible.
          builder: (context, child) => Column(
            children: [
              const DemoRibbon(),
              Expanded(
                child: MediaQuery.removePadding(context: context, removeTop: true, child: child ?? const SizedBox()),
              ),
            ],
          ),
          home: const RootGate(),
        ),
      ),
    );
  }
}

/// Role-based routing: patient app vs care-team portal vs welcome.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.loggedIn) return const WelcomeScreen();
    if (app.isCareTeam) return const DoctorShell();
    return PatientGate(key: ValueKey('patient-${app.patientId}'));
  }
}
