import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/controls.dart';
import '../widgets/scaffold.dart';
import 'register_screen.dart';
import 'settings_screen.dart';

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 22, this.suffix = true});
  final double size;
  final bool suffix;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Semantics(
      label: 'FootGuard 360 AI',
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Container(
            width: size * 1.25,
            height: size * 1.25,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Tok.cobalt, borderRadius: BorderRadius.circular(size * 0.4)),
            child: Text('F', style: TextStyle(fontFamily: Tok.display, fontSize: size * 0.85, height: 1, color: Tok.onCard)),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: Text.rich(maxLines: 1, overflow: TextOverflow.ellipsis, TextSpan(children: [
              TextSpan(text: 'FOOTGUARD', style: TextStyle(fontFamily: Tok.display, fontSize: size, height: 1, letterSpacing: 0.4, color: fg.text)),
              if (suffix) TextSpan(text: '  360 AI', style: T.mono(size * 0.5, color: fg.muted, spacing: 0.1)),
            ])),
            ),
          ),
        ]),
      ),
    );
  }
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _phone = TextEditingController();
  final _pw = TextEditingController();
  final _infoKey = GlobalKey<AsyncViewState<Map<String, dynamic>>>();
  String? _busy;
  String? _error;
  bool _showManual = false;

  @override
  void dispose() {
    _phone.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _login(String phone, String password, {String? busyKey}) async {
    final app = context.read<AppState>();
    setState(() {
      _busy = busyKey ?? 'manual';
      _error = null;
    });
    try {
      final r = await app.api.post('/api/auth/login', {'phone': phone.trim(), 'password': password});
      await app.setSession(asM(r));
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final w = MediaQuery.sizeOf(context).width;
    String summary() => '${app.t('welcome.statement')} ${app.t('welcome.tagline')} ${app.t('welcome.card_body')}';

    return Scaffold(
      body: PhoneWidth(
        max: 620,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(child: Align(alignment: Alignment.centerLeft, child: Wordmark(suffix: w >= 520))),
              const SizedBox(width: 10),
              const LangPicker(compact: true),
              const SizedBox(width: 6),
              const ThemeToggle(),
              const SizedBox(width: 6),
              SpeakButton(summary: summary),
            ]),
            const SizedBox(height: 44),
            PopIn(
              child: Text(app.t('welcome.statement').toUpperCase(),
                  style: T.display(w < 400 ? 58 : 76, color: fg.text, height: 0.98)),
            ),
            const SizedBox(height: 18),
            PopIn(
              delayMs: 120,
              child: Text(app.t('welcome.tagline'), style: T.body(19, color: fg.muted, height: 1.5)),
            ),
            const SizedBox(height: 30),
            MessageCard(
              from: app.t('welcome.card_from'),
              time: 'NOW',
              body: app.t('welcome.card_body'),
              tone: CardTone.violet,
              delayMs: 240,
            ),
            SectionLabel(app.t('welcome.demo_accounts')),
            Text(app.t('welcome.demo_hint'), style: T.body(17, color: fg.muted)),
            const SizedBox(height: 12),
            AsyncView<Map<String, dynamic>>(
              key: _infoKey,
              load: () => app.api.getMap('/api/demo/info'),
              builder: (context, info, reload) => _DemoAccounts(
                info: info,
                busy: _busy,
                onPick: (phone) => _login(phone, (info['password'] ?? 'demo1234').toString(), busyKey: phone),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              MessageCard(from: app.t('home.from_server'), body: _error!, tone: CardTone.alert),
            ],
            SectionLabel(app.t('welcome.manual_login')),
            if (!_showManual)
              BigButton(
                label: app.t('auth.login'),
                icon: Icons.phone_iphone_rounded,
                onPressed: () => setState(() => _showManual = true),
              )
            else ...[
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                style: T.body(19),
                decoration: InputDecoration(labelText: app.t('auth.phone')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pw,
                obscureText: true,
                style: T.body(19),
                decoration: InputDecoration(labelText: app.t('auth.password')),
                onSubmitted: (_) => _login(_phone.text, _pw.text),
              ),
              const SizedBox(height: 12),
              BigButton(
                label: app.t('auth.login'),
                icon: Icons.login_rounded,
                tone: BigTone.primary,
                busy: _busy == 'manual',
                onPressed: () => _login(_phone.text, _pw.text),
              ),
            ],
            const SizedBox(height: 12),
            BigButton(
              label: '${app.t('welcome.new_here')} ${app.t('auth.register')}',
              icon: Icons.person_add_alt_1_rounded,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen())),
            ),
            const SizedBox(height: 26),
            Center(
              child: TextButton.icon(
                onPressed: () async {
                  await showServerDialog(context);
                  _infoKey.currentState?.reload();
                },
                icon: Icon(Icons.dns_outlined, size: 18, color: fg.muted),
                label: Text('${app.t('settings.server')}: ${app.apiBase}', style: T.mono(11.5, color: fg.muted)),
              ),
            ),
            const SizedBox(height: 6),
            Text(app.t('common.not_a_diagnosis'), textAlign: TextAlign.center, style: T.mono(11, color: fg.muted)),
          ],
        ),
      ),
    );
  }
}

class _DemoAccounts extends StatelessWidget {
  const _DemoAccounts({required this.info, required this.busy, required this.onPick});

  final Map<String, dynamic> info;
  final String? busy;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final patients = asL(info['patients']);
    final team = [...asL(info['doctors']).map((d) => {...d, 'role': 'doctor'}), ...asL(info['staff'])];
    Widget tile(Map<String, dynamic> p, {required bool patient, int i = 0}) {
      final phone = '${p['phone']}';
      final isBusy = busy == phone;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: PopIn(
          delayMs: 60 * i,
          child: Panel(
            onTap: busy == null ? () => onPick(phone) : null,
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: patient ? Tok.cobalt : Tok.green),
                child: Text('${p['name']}'.replaceAll('Dr. ', '').substring(0, 1).toUpperCase(),
                    style: TextStyle(fontFamily: Tok.display, fontSize: 22, height: 1, color: Tok.onCard)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${p['name']}', style: T.body(18, weight: FontWeight.w600))),
                    if (p['language'] != null) MonoLabel('${p['language']}'.toUpperCase()),
                  ]),
                  const SizedBox(height: 2),
                  MonoLabel(patient ? phone : '${p['role'] ?? ''} · $phone'),
                  if (p['story'] != null) ...[
                    const SizedBox(height: 6),
                    Text('${p['story']}', style: T.body(15.5, color: fg.muted, height: 1.35)),
                  ],
                ]),
              ),
              const SizedBox(width: 8),
              if (isBusy)
                const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
              else
                Icon(Icons.arrow_forward_rounded, color: fg.muted),
            ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MonoLabel(app.t('welcome.patients')),
      const SizedBox(height: 8),
      for (var i = 0; i < patients.length; i++) tile(patients[i], patient: true, i: i),
      const SizedBox(height: 8),
      MonoLabel(app.t('welcome.care_team')),
      const SizedBox(height: 8),
      for (final t in team) tile(t, patient: false),
    ]);
  }
}
