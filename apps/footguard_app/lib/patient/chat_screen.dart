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
import 'help_now.dart';
import 'patient_shell.dart';

/// Two clearly labelled lanes: AI assistant (approved guide only) and My doctor / nurse.
/// Red-flag words skip the AI lane on the server and come back as a system alert card.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _key = GlobalKey<AsyncViewState<List<Map<String, dynamic>>>>();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _msgs = [];
  String _lane = 'ai';
  bool _sending = false;
  bool _calling = false;
  String? _clinic;
  bool _wasVisible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = PatientScope.maybeOf(context)?.index == 3;
    if (visible && !_wasVisible) _key.currentState?.reload();
    _wasVisible = visible;
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final app = context.read<AppState>();
    if (_clinic == null) {
      try {
        _clinic = asM(asM(await app.api.getMap('/api/me/profile'))['doctor'])['phone'] as String?;
      } catch (_) {}
    }
    return app.api.getList('/api/me/chat');
  }

  bool _mine(Map<String, dynamic> m) {
    final app = context.read<AppState>();
    if (app.userId != null) return m['sender_id'] == app.userId;
    return m['sender_id'] != null && m['lane'] == 'ai';
  }

  Future<void> _send() async {
    final app = context.read<AppState>();
    final text = _input.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      final r = await app.api.post('/api/me/chat', {'text': text, 'language': app.apiLang});
      final added = asL(r);
      _input.clear();
      setState(() {
        _msgs = [..._msgs, ...added];
        if (added.any((m) => m['lane'] == 'system' || m['red_flag'] == true)) _lane = 'human';
      });
      _toBottom();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _callback() async {
    final app = context.read<AppState>();
    setState(() => _calling = true);
    try {
      await app.api.post('/api/me/callback');
      if (mounted) toast(context, app.t('appts.callback_done'));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _calling = false);
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 400), curve: Tok.easeStrong);
      }
    });
  }

  List<Map<String, dynamic>> _visible() =>
      _msgs.where((m) => m['lane'] == 'system' || m['lane'] == _lane).toList();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return FgScaffold(
      title: app.t('chat.title'),
      summary: () {
        final v = _visible();
        final last = v.isEmpty ? app.t('chat.empty') : '${v.last['text']}';
        return '${_lane == 'ai' ? app.t('chat.ai_lane') : app.t('chat.human_lane')}. '
            '${_lane == 'ai' ? app.t('chat.ai_note') : app.t('chat.human_note')} $last';
      },
      body: AsyncView<List<Map<String, dynamic>>>(
        key: _key,
        load: _load,
        onData: (d) {
          _msgs = d;
          _toBottom();
        },
        builder: (context, _, reload) {
          final msgs = _visible();
          final counts = {
            'ai': _msgs.where((m) => m['lane'] == 'ai').length,
            'human': _msgs.where((m) => m['lane'] == 'human').length,
          };
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(children: [
                for (final lane in ['ai', 'human']) ...[
                  Expanded(
                    child: _LaneTab(
                      label: lane == 'ai' ? app.t('chat.ai_lane') : app.t('chat.human_lane'),
                      icon: lane == 'ai' ? Icons.auto_awesome_rounded : Icons.medical_services_rounded,
                      color: lane == 'ai' ? Tok.plum : Tok.green,
                      count: counts[lane]!,
                      selected: _lane == lane,
                      onTap: () {
                        setState(() => _lane = lane);
                        _toBottom();
                      },
                    ),
                  ),
                  if (lane == 'ai') const SizedBox(width: 8),
                ],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(children: [
                Icon(Icons.info_outline_rounded, size: 18, color: fg.muted),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(_lane == 'ai' ? app.t('chat.ai_note') : app.t('chat.human_note'),
                        style: T.body(14.5, color: fg.muted))),
              ]),
            ),
            if (_lane == 'human')
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: BigButton(
                  label: app.t('appts.talk_human'),
                  icon: Icons.support_agent_rounded,
                  tone: BigTone.mint,
                  busy: _calling,
                  onPressed: _callback,
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: reload,
                child: msgs.isEmpty
                    ? ListView(children: [
                        const SizedBox(height: 80),
                        Center(child: MonoLabel(app.t('chat.empty'))),
                      ])
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                        itemCount: msgs.length,
                        itemBuilder: (context, i) => _bubble(app, msgs[i]),
                      ),
              ),
            ),
            _composer(app),
          ]);
        },
      ),
    );
  }

  Widget _bubble(AppState app, Map<String, dynamic> m) {
    final fg = context.fg;
    final time = hhmm(parseTs(m['created_at']));
    if (m['lane'] == 'system') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: HelpNowCard(text: '${m['text']}', clinicPhone: _clinic),
      );
    }
    final mine = _mine(m);
    if (mine) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, left: 48),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          decoration: BoxDecoration(
            color: m['red_flag'] == true ? Tok.alert.withValues(alpha: 0.16) : fg.surface2,
            borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(22), topRight: Radius.circular(22), bottomLeft: Radius.circular(22), bottomRight: Radius.circular(6)),
            border: Border.all(color: m['red_flag'] == true ? Tok.alert : fg.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            MonoLabel('${app.t('chat.you')} → ${m['lane'] == 'ai' ? app.t('chat.ai_lane') : app.t('chat.human_lane')} · $time', size: 10),
            const SizedBox(height: 4),
            Text('${m['text']}', style: T.body(17.5)),
          ]),
        ),
      );
    }
    final ai = m['lane'] == 'ai';
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10, right: 36),
        child: MessageCard(
          from: ai ? '${app.t('chat.ai_lane')}${m['kb_id'] != null ? ' · KB ${m['kb_id']}' : ''}' : app.t('chat.human_lane'),
          time: time,
          body: '${m['text']}',
          tone: ai ? CardTone.violet : CardTone.mint,
          trailing: IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: app.t('common.read_aloud'),
            icon: Icon(Icons.volume_up_rounded, size: 18, color: Tok.onCard2),
            onPressed: () => Speaker.say('${m['text']}', m['language'] == 'hi' ? 'hi' : app.lang),
          ),
        ),
      ),
    );
  }

  Widget _composer(AppState app) {
    final fg = context.fg;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 104),
      decoration: BoxDecoration(color: fg.ink, border: Border(top: BorderSide(color: fg.line))),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _input,
            minLines: 1,
            maxLines: 4,
            style: T.body(18),
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _send(),
            decoration: InputDecoration(hintText: app.t('chat.hint')),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 56,
          height: 56,
          child: Material(
            color: fg.text,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _sending ? null : _send,
              child: Center(
                child: _sending
                    ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg.ink))
                    : Icon(Icons.arrow_upward_rounded, color: fg.ink, semanticLabel: app.t('chat.send')),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _LaneTab extends StatelessWidget {
  const _LaneTab(
      {required this.label, required this.icon, required this.color, required this.count, required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Tok.fast,
          curve: Tok.easeStrong,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? color : fg.surface,
            borderRadius: BorderRadius.circular(Tok.rCard),
            border: Border.all(color: selected ? Colors.transparent : fg.line),
          ),
          child: Row(children: [
            Icon(icon, size: 20, color: selected ? Tok.onCard : fg.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label.toUpperCase(),
                  style: T.mono(11.5, color: selected ? Tok.onCard : fg.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            MonoLabel('$count', size: 11, color: selected ? Tok.onCard2 : null),
          ]),
        ),
      ),
    );
  }
}
