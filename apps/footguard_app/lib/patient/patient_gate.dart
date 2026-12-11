import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart';
import '../widgets/scaffold.dart';
import '../widgets/status_disc.dart';
import 'glucose_screen.dart';
import 'patient_shell.dart';

/// After login: sync today's simulated insole data (demo), then ask the PRD "first question"
/// (latest blood sugar) if nothing is recorded today, then open the patient app.
class PatientGate extends StatefulWidget {
  const PatientGate({super.key});

  @override
  State<PatientGate> createState() => _PatientGateState();
}

enum _Stage { loading, error, glucose, app }

class _PatientGateState extends State<PatientGate> {
  _Stage _stage = _Stage.loading;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final app = context.read<AppState>();
    setState(() => _stage = _Stage.loading);
    final pid = app.patientId;
    if (pid != null && !app.ticked.contains(pid)) {
      try {
        // Demo only: bring today's simulated frames up to "now". Fails harmlessly when demo mode is off
        // or for a hand-registered patient without a simulator persona.
        await app.api.post('/api/demo/tick/$pid');
      } catch (_) {}
      app.ticked.add(pid);
    }
    try {
      final fq = await app.api.getMap('/api/me/first-question');
      if (!mounted) return;
      setState(() => _stage = (fq['needs_glucose'] == true && !app.glucoseAsked) ? _Stage.glucose : _Stage.app);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _stage = _Stage.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    switch (_stage) {
      case _Stage.loading:
        return Scaffold(
          body: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const StatusDisc(size: 120, color: Tok.cobalt, child: SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 3, color: Tok.onCard))),
              const SizedBox(height: 28),
              Text((app.userName ?? '').toUpperCase(), style: T.display(40)),
              const SizedBox(height: 8),
              MonoLabel(app.t('home.syncing')),
            ]),
          ),
        );
      case _Stage.error:
        return Scaffold(
          body: Column(children: [
            Expanded(child: ErrorView(error: _error!, onRetry: _start)),
            TextButton(onPressed: app.logout, child: Text(app.t('auth.logout'))),
            const SizedBox(height: 20),
          ]),
        );
      case _Stage.glucose:
        return GlucoseScreen(
          firstQuestion: true,
          onDone: () {
            app.glucoseAsked = true;
            setState(() => _stage = _Stage.app);
          },
        );
      case _Stage.app:
        return const PatientShell();
    }
  }
}
