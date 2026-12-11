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

/// Edit the backend address (persisted). Returns after save.
Future<void> showServerDialog(BuildContext context) async {
  final app = context.read<AppState>();
  final c = TextEditingController(text: app.apiBase);
  String? status;
  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setS) => AlertDialog(
        title: Text(app.t('settings.server'), style: T.serif(28, color: context.fg.text)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: c, style: T.mono(15, spacing: 0), decoration: InputDecoration(hintText: app.t('settings.server_hint'))),
          const SizedBox(height: 10),
          if (status != null) Text(status!, style: T.body(15, color: context.fg.muted)),
        ]),
        actions: [
          TextButton(
            onPressed: () async {
              await app.setApiBase(c.text);
              try {
                await app.api.get('/api/demo/info');
                setS(() => status = '✓ ${app.t('settings.ok')}');
              } catch (e) {
                setS(() => status = errText(e));
              }
            },
            child: Text(app.t('settings.test')),
          ),
          TextButton(
            onPressed: () async {
              await app.setApiBase(c.text);
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(app.t('common.save')),
          ),
        ],
      ),
    ),
  );
  c.dispose();
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _cgName = TextEditingController();
  final _cgPhone = TextEditingController();
  bool _saving = false;
  Map<String, dynamic>? _profile;

  @override
  void dispose() {
    _cgName.dispose();
    _cgPhone.dispose();
    super.dispose();
  }

  Future<void> _saveCaregiver() async {
    final app = context.read<AppState>();
    setState(() => _saving = true);
    try {
      await app.api.patch('/api/me/profile', {
        'caregiver_name': _cgName.text.trim(),
        'caregiver_phone': _cgPhone.text.trim(),
        'caregiver_consent': _cgName.text.trim().isNotEmpty,
      });
      if (mounted) toast(context, app.t('settings.saved'));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    Widget seg(String label, bool on, VoidCallback tap) => Expanded(
          child: BigButton(label: label, tone: on ? BigTone.primary : BigTone.secondary, onPressed: tap),
        );
    return FgScaffold(
      title: app.t('settings.title'),
      bottomPad: 24,
      summary: () => '${app.t('settings.title')}. ${app.userName ?? ''}. '
          '${app.t('common.language')}: ${app.langName}.',
      body: AsyncView<Map<String, dynamic>>(
        load: () => app.api.getMap('/api/me/profile'),
        onData: (p) {
          _profile = p;
          final pt = asM(p['patient']);
          _cgName.text = '${pt['caregiver_name'] ?? ''}';
          _cgPhone.text = '${pt['caregiver_phone'] ?? ''}';
        },
        builder: (context, p, reload) {
          final user = asM(p['user']);
          final pt = asM(p['patient']);
          final doc = asM(p['doctor']);
          final meds = (pt['medicines'] as List?)?.join(' · ') ?? '';
          return ListView(
            padding: FgScaffold.pad(40),
            children: [
              const SizedBox(height: 12),
              Text('${user['name'] ?? ''}'.toUpperCase(), style: T.display(46)),
              MonoLabel('${user['phone'] ?? ''} · ${pt['diabetes_type'] ?? ''} · IWGDF ${pt['risk_group'] ?? '—'}'),
              SectionLabel(app.t('common.language')),
              Row(children: [
                for (var i = 0; i < AppState.languages.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: BigButton(
                        label: AppState.languages[i].name,
                        tone: app.lang == AppState.languages[i].code ? BigTone.primary : BigTone.secondary,
                        onPressed: () => app.setLang(AppState.languages[i].code)),
                  ),
                ],
              ]),
              SectionLabel(app.t('settings.theme')),
              Row(children: [
                seg(app.t('settings.dark'), app.themeMode == ThemeMode.dark, () => app.setTheme(ThemeMode.dark)),
                const SizedBox(width: 10),
                seg(app.t('settings.light'), app.themeMode == ThemeMode.light, () => app.setTheme(ThemeMode.light)),
              ]),
              if (doc.isNotEmpty) ...[
                SectionLabel(app.t('settings.my_doctor')),
                Panel(
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${doc['name']}', style: T.body(19, weight: FontWeight.w700)),
                        MonoLabel('${doc['phone']}'),
                      ]),
                    ),
                    IconButton.filled(
                      onPressed: () => callNumber('${doc['phone']}'),
                      style: IconButton.styleFrom(backgroundColor: Tok.green, foregroundColor: Tok.onCard, minimumSize: const Size(52, 52)),
                      icon: const Icon(Icons.call_rounded),
                      tooltip: app.t('common.call'),
                    ),
                  ]),
                ),
              ],
              if (meds.isNotEmpty) ...[
                SectionLabel(app.t('settings.medicines')),
                Panel(child: Text(meds, style: T.body(17))),
              ],
              SectionLabel(app.t('settings.caregiver')),
              TextField(controller: _cgName, style: T.body(18), decoration: InputDecoration(labelText: app.t('auth.caregiver_name'))),
              const SizedBox(height: 10),
              TextField(
                  controller: _cgPhone,
                  keyboardType: TextInputType.phone,
                  style: T.body(18),
                  decoration: InputDecoration(labelText: app.t('auth.caregiver_phone'))),
              const SizedBox(height: 10),
              BigButton(label: app.t('common.save'), icon: Icons.save_rounded, busy: _saving, onPressed: _saveCaregiver),
              SectionLabel(app.t('settings.server')),
              Panel(
                onTap: () => showServerDialog(context),
                child: Row(children: [
                  Icon(Icons.dns_outlined, color: fg.muted),
                  const SizedBox(width: 12),
                  Expanded(child: Text(app.apiBase, style: T.mono(14, spacing: 0))),
                  Icon(Icons.edit_rounded, color: fg.muted, size: 20),
                ]),
              ),
              const SizedBox(height: 24),
              BigButton(
                label: app.t('auth.logout'),
                icon: Icons.logout_rounded,
                tone: BigTone.danger,
                onPressed: () async {
                  await Speaker.stop();
                  await app.logout();
                  if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                },
              ),
              const SizedBox(height: 16),
              Text(app.t('common.not_a_diagnosis'), textAlign: TextAlign.center, style: T.mono(10.5, color: fg.muted)),
              if (_profile?['ribbon'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${_profile!['ribbon']}', textAlign: TextAlign.center, style: T.mono(10.5, color: fg.muted)),
                ),
            ],
          );
        },
      ),
    );
  }
}
