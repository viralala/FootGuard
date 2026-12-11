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

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pw = TextEditingController();
  final _otp = TextEditingController();
  final _age = TextEditingController();
  final _clinic = TextEditingController(text: 'DOC1');
  final _cgName = TextEditingController();
  final _cgPhone = TextEditingController();
  bool _consent = false;
  bool _otpSent = false;
  bool _busy = false;
  String? _error;
  late String _lang = context.read<AppState>().lang;

  @override
  void dispose() {
    for (final c in [_name, _phone, _pw, _otp, _age, _clinic, _cgName, _cgPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final app = context.read<AppState>();
    if (!_consent) {
      setState(() => _error = app.t('auth.consent_needed'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await app.api.post('/api/auth/register', {
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'password': _pw.text,
        'otp': _otp.text.trim(),
        'language': AppState.languages.firstWhere((l) => l.code == _lang).server,
        'age': int.tryParse(_age.text.trim()),
        'clinic_code': _clinic.text.trim().isEmpty ? null : _clinic.text.trim(),
        'caregiver_name': _cgName.text.trim().isEmpty ? null : _cgName.text.trim(),
        'caregiver_phone': _cgPhone.text.trim().isEmpty ? null : _cgPhone.text.trim(),
        'caregiver_consent': _cgName.text.trim().isNotEmpty,
        'consent': true,
      });
      await app.setLang(_lang, syncServer: false);
      await app.setSession(asM(r));
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    Widget field(TextEditingController c, String label,
            {TextInputType? kb, bool obscure = false, String? helper}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextField(
            controller: c,
            keyboardType: kb,
            obscureText: obscure,
            style: T.body(19),
            decoration: InputDecoration(labelText: label, helperText: helper, helperStyle: T.mono(11, color: fg.muted)),
          ),
        );

    return FgScaffold(
      title: app.t('auth.register'),
      summary: () => '${app.t('auth.register')}. ${app.t('auth.consent_title')}. ${app.t('auth.consent_body')}',
      bottomPad: 24,
      body: ListView(
        padding: FgScaffold.pad(40),
        children: [
          const SizedBox(height: 14),
          field(_name, app.t('auth.name')),
          field(_phone, app.t('auth.phone'), kb: TextInputType.phone),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: field(_otp, app.t('auth.otp'), kb: TextInputType.number, helper: app.t('auth.otp_hint'))),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: BigButton(
                label: app.t('auth.send_otp'),
                expand: false,
                onPressed: () {
                  setState(() => _otpSent = true);
                  toast(context, app.t('auth.otp_sent'));
                },
              ),
            ),
          ]),
          if (_otpSent) Padding(padding: const EdgeInsets.only(bottom: 10), child: MonoLabel(app.t('auth.otp_sent'))),
          field(_pw, app.t('auth.password'), obscure: true),
          field(_age, app.t('auth.age'), kb: TextInputType.number),
          field(_clinic, app.t('auth.clinic_code'), helper: app.t('auth.clinic_code_hint')),
          field(_cgName, app.t('auth.caregiver_name')),
          field(_cgPhone, app.t('auth.caregiver_phone'), kb: TextInputType.phone),
          MonoLabel(app.t('auth.language_pref')),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final l in AppState.languages)
              ChoiceChip(
                label: Text(l.name, style: T.body(17, color: _lang == l.code ? fg.ink : fg.text)),
                selected: _lang == l.code,
                onSelected: (_) => setState(() => _lang = l.code),
              ),
          ]),
          const SizedBox(height: 18),
          MessageCard(
            from: app.t('auth.consent_title'),
            body: app.t('auth.consent_body'),
            tone: CardTone.blue,
            footer: InkWell(
              onTap: () => setState(() => _consent = !_consent),
              child: Row(children: [
                Checkbox(
                  value: _consent,
                  onChanged: (v) => setState(() => _consent = v ?? false),
                ),
                Expanded(child: Text(app.t('auth.consent_agree'), style: T.body(17, weight: FontWeight.w600, color: Tok.onCard))),
              ]),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            MessageCard(from: app.t('home.from_server'), body: _error!, tone: CardTone.alert),
          ],
          const SizedBox(height: 16),
          BigButton(
            label: app.t('auth.register'),
            icon: Icons.check_rounded,
            tone: BigTone.primary,
            busy: _busy,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
