import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/controls.dart';

/// Text of the first urgent recommendation (so the card explains the actual reason), or null.
String? urgentText(AppState app, List<Map<String, dynamic>> recs) {
  for (final r in recs) {
    if (r['kind'] == 'urgent') return app.pick(r, 'text');
  }
  return null;
}

/// Red "Get help now" card with call buttons (clinic + 112).
class HelpNowCard extends StatelessWidget {
  const HelpNowCard({super.key, this.text, this.clinicPhone, this.title});

  final String? text;
  final String? title;
  final String? clinicPhone;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return MessageCard(
      from: app.t('chat.safety'),
      time: 'NOW',
      title: title ?? app.t('common.get_help_now'),
      body: (text == null || text!.isEmpty) ? app.t('help.body') : text!,
      tone: CardTone.alert,
      footer: CallButtons(clinicPhone: clinicPhone, onAlert: true),
    );
  }
}

class CallButtons extends StatelessWidget {
  const CallButtons({super.key, this.clinicPhone, this.onAlert = false});

  final String? clinicPhone;
  final bool onAlert;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    Widget btn(String label, IconData icon, String number, bool primary) => Expanded(
          child: Material(
            color: onAlert ? (primary ? Tok.onCard : Colors.black.withValues(alpha: 0.22)) : (primary ? Tok.red : context.fg.surface2),
            borderRadius: BorderRadius.circular(99),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () => callNumber(number),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, color: onAlert && primary ? Tok.red : Tok.onCard, size: 22),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(label,
                          textAlign: TextAlign.center,
                          style: T.body(16.5,
                              weight: FontWeight.w600, color: onAlert && primary ? Tok.red : Tok.onCard, height: 1.1)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
    return Row(children: [
      if (clinicPhone != null) ...[
        btn(app.t('common.call_clinic'), Icons.local_hospital_rounded, clinicPhone!, true),
        const SizedBox(width: 10),
      ],
      btn(app.t('common.call_112'), Icons.emergency_rounded, '112', clinicPhone == null),
    ]);
  }
}

/// Full-screen "Get help now" (urgent check-in result, red-flag chat, urgent sugar).
class GetHelpNowScreen extends StatelessWidget {
  const GetHelpNowScreen({super.key, this.clinicPhone, this.text});

  final String? clinicPhone;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final body = (text == null || text!.isEmpty) ? app.t('help.body') : text!;
    return Scaffold(
      backgroundColor: Tok.red,
      body: SafeArea(
        child: Stack(children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                children: [
                  Row(children: [
                    Text(app.t('chat.safety').toUpperCase(), style: T.mono(12, color: Colors.white70)),
                    const Spacer(),
                    Theme(
                      data: Theme.of(context).copyWith(
                          extensions: [context.fg.copyWith(text: Colors.white, line: Colors.white54)]),
                      child: SpeakButton(summary: () => '${app.t('help.title')}. $body'),
                    ),
                  ]),
                  const SizedBox(height: 40),
                  const Icon(Icons.emergency_rounded, color: Colors.white, size: 64),
                  const SizedBox(height: 16),
                  Text(app.t('help.title').toUpperCase(), style: T.display(72, color: Colors.white, height: 0.98)),
                  const SizedBox(height: 18),
                  Text(body, style: T.body(21, color: Colors.white, height: 1.45)),
                  const SizedBox(height: 32),
                  CallButtons(clinicPhone: clinicPhone, onAlert: true),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(56, 56)),
                    child: Text(app.t('common.close'), style: T.body(18, weight: FontWeight.w700, color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
