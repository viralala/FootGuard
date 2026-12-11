import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/cards.dart';
import '../widgets/scaffold.dart';
import 'appointments_screen.dart';
import 'insights_screen.dart';
import 'patient_shell.dart';
import 'settings_screen.dart';
import 'timers_screen.dart';
import 'touch_test_screen.dart';
import 'trends_screen.dart';

/// "More" tab: story-style cards to the secondary screens.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = <(String, IconData, Color, Widget, bool)>[
      (app.t('more.insights'), Icons.psychology_alt_rounded, Tok.plum, const InsightsScreen(), false),
      (app.t('more.trends'), Icons.show_chart_rounded, Tok.cobalt, const TrendsScreen(), false),
      (app.t('more.touch_test'), Icons.touch_app_rounded, Tok.green, const TouchTestScreen(), false),
      (app.t('more.timers'), Icons.timer_rounded, Tok.red, const TimersScreen(), false),
      (app.t('more.appointments'), Icons.event_available_rounded, Tok.cobalt, const AppointmentsScreen(), false),
      (app.t('more.settings'), Icons.tune_rounded, Tok.plum, const SettingsScreen(), false),
    ];
    return FgScaffold(
      title: app.t('more.title'),
      summary: () => items.map((e) => e.$1).join(', '),
      body: LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 40 - 14) / 2;
        return ListView(
          padding: FgScaffold.pad(120),
          children: [
            const SizedBox(height: 14),
            Wrap(spacing: 14, runSpacing: 14, children: [
              for (var i = 0; i < items.length; i++)
                SizedBox(
                  width: w,
                  child: PopIn(
                    delayMs: 80 * i,
                    child: _StoryCard(
                      index: i,
                      count: items.length,
                      label: items[i].$1,
                      icon: items[i].$2,
                      color: items[i].$3,
                      hatch: items[i].$5,
                      onTap: () async {
                        final scope = PatientScope.maybeOf(context);
                        final r = await Navigator.of(context).push(MaterialPageRoute(builder: (_) => items[i].$4));
                        if (r == true) scope?.bump();
                      },
                    ),
                  ),
                ),
            ]),
          ],
        );
      }),
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard(
      {required this.index,
      required this.count,
      required this.label,
      required this.icon,
      required this.color,
      required this.hatch,
      required this.onTap});
  final int index, count;
  final String label;
  final IconData icon;
  final Color color;
  final bool hatch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: AspectRatio(
        aspectRatio: 0.84,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(Tok.rCard),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text('0${index + 1}', style: T.mono(11.5, color: Tok.onCard2)),
                  const Spacer(),
                  Icon(icon, color: Tok.onCard, size: 28),
                ]),
                const Spacer(),
                Text(label, style: T.serif(23, color: Tok.onCard, height: 1.1)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
