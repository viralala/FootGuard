import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/controls.dart';
import '../widgets/foot_heat_map.dart';
import '../widgets/scaffold.dart';
import 'patient_shell.dart';

class ShoesScreen extends StatefulWidget {
  const ShoesScreen({super.key});

  @override
  State<ShoesScreen> createState() => _ShoesScreenState();
}

class _ShoesData {
  _ShoesData(this.foot, this.latest);
  final Map<String, dynamic> foot;
  final Map<String, dynamic> latest;
}

class _ShoesScreenState extends State<ShoesScreen> {
  final _key = GlobalKey<AsyncViewState<_ShoesData>>();
  _ShoesData? _data;
  bool _live = false;
  Timer? _timer;
  FootData? _liveData;
  String? _liveTs;
  bool _sending = false;
  bool _visible = true;
  ValueNotifier<int>? _refresh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = PatientScope.maybeOf(context);
    _visible = scope == null || scope.index == 1;
    if (!_visible) _stopTimer();
    if (_visible && _live && _timer == null) _startTimer();
    final r = scope?.refresh;
    if (r != _refresh) {
      _refresh?.removeListener(_reload);
      _refresh = r?..addListener(_reload);
    }
  }

  @override
  void dispose() {
    _stopTimer();
    _refresh?.removeListener(_reload);
    super.dispose();
  }

  void _reload() => _key.currentState?.reload();

  Future<_ShoesData> _load() async {
    final app = context.read<AppState>();
    final r = await Future.wait([
      app.api.getMap('/api/me/foot', query: {'lang': app.apiLang}),
      app.api.getMap('/api/readings/latest'),
    ]);
    return _ShoesData(r[0], r[1]);
  }

  void _setLive(bool on) {
    setState(() => _live = on);
    if (on) {
      _startTimer();
    } else {
      _stopTimer();
      setState(() => _liveData = null);
    }
  }

  void _startTimer() {
    _stopTimer();
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Map<String, dynamic>? _lastLive;

  Future<void> _poll() async {
    final app = context.read<AppState>();
    final pid = app.patientId;
    if (pid == null) return;
    try {
      final m = await app.api.getMap('/api/demo/live/$pid');
      if (!mounted || !_live) return;
      _lastLive = m;
      setState(() {
        _liveData = FootData.fromLive(m, threshold: asD(_data?.foot['delta_t_threshold_c']) ?? 2.2);
        _liveTs = m['ts'] as String?;
      });
    } catch (e) {
      if (mounted) {
        _setLive(false);
        toast(context, errText(e));
      }
    }
  }

  /// POST one frame per shoe tagged source=live, so the LIVE path can be shown without hardware.
  Future<void> _sendTestFrame() async {
    final app = context.read<AppState>();
    setState(() => _sending = true);
    try {
      var live = _lastLive;
      if (live == null && app.patientId != null) {
        try {
          live = await app.api.getMap('/api/demo/live/${app.patientId}');
        } catch (_) {}
      }
      final frames = <Map<String, dynamic>>[];
      for (final f in ['L', 'R']) {
        final s = asM(asM(live?['shoes'])[f]);
        final last = asM(asM(_data?.latest['frames'])[f]);
        final p = asM(s['pressure_kpa']).isNotEmpty ? asM(s['pressure_kpa']) : asM(last['pressure_kpa']);
        final t = asM(s['temp_c']).isNotEmpty ? asM(s['temp_c']) : asM(last['temp_c']);
        frames.add({
          'shoe': f,
          'p': [for (final k in pressureSites) asD(p[k]) ?? 0],
          't': [for (final k in tempSites) asD(t[k])],
          'rh': asD(s['humidity']) ?? asD(last['humidity']),
          'steps': asI(s['steps']) ?? 0,
          'battery': asD(s['battery_pct']) ?? asD(last['battery_pct']),
          'interval_s': 60,
        });
      }
      await app.api.post('/api/readings/batch', {'frames': frames, 'source': 'live', 'transport': 'ble'});
      if (!mounted) return;
      toast(context, app.t('shoes.sent_test'));
      _reload();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _syncNow() async {
    final app = context.read<AppState>();
    try {
      await app.api.post('/api/demo/tick/${app.patientId}');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    _reload();
  }

  void _showConnect() {
    final app = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final fg = context.fg;
        Widget step(IconData icon, String title, String body) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Panel(
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, color: fg.accent, size: 28),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      MonoLabel(title),
                      const SizedBox(height: 6),
                      Text(body, style: T.body(17)),
                    ]),
                  ),
                ]),
              ),
            );
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                Row(children: [
                  Expanded(child: Text(app.t('shoes.connect_title'), style: T.serif(28, color: fg.text))),
                  SpeakButton(
                      summary: () =>
                          '${app.t('shoes.connect_esp32')} ${app.t('shoes.connect_arduino')} ${app.t('shoes.connect_note')}'),
                ]),
                const SizedBox(height: 16),
                step(Icons.bluetooth_rounded, 'ESP32 · BLE', app.t('shoes.connect_esp32')),
                step(Icons.usb_rounded, 'ARDUINO UNO · USB', app.t('shoes.connect_arduino')),
                MessageCard(from: app.t('home.from_footguard'), body: '${app.t('shoes.connect_note')} ${app.t('shoes.connect_demo')}'),
                const SizedBox(height: 14),
                BigButton(label: app.t('common.close'), onPressed: () => Navigator.pop(context)),
              ],
            ),
          ),
        );
      },
    );
  }

  String _summary(AppState app) {
    final f = _data?.foot;
    if (f == null) return app.t('nav.shoes');
    final dts = asL(f['delta_t'])
        .map((d) => '${app.t('sites.${d['site']}')} ${fmtSigned(d['delta_t_c'])} °C')
        .join(', ');
    return '${app.t('shoes.heatmap')}. ${app.t('shoes.delta_t')}: $dts. '
        '${app.t('shoes.limit')} ${fmtNum(f['delta_t_threshold_c'])} °C. '
        '${app.t('shoes.steps')} ${fmtInt(f['steps'])}.';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FgScaffold(
      title: app.t('home.my_shoes'),
      summary: () => _summary(app),
      body: AsyncView<_ShoesData>(
        key: _key,
        load: _load,
        onData: (d) => _data = d,
        builder: (context, d, reload) => RefreshIndicator(onRefresh: reload, child: _body(context, app, d)),
      ),
    );
  }

  /// Live frames are instantaneous (not daily p95), so scale the colours to the current frame.
  static double _liveScale(FootData d) {
    var m = 120.0;
    for (final f in d.pressure.values) {
      for (final v in f.values) {
        if (v != null && v * 1.15 > m) m = v * 1.15;
      }
    }
    return (m / 10).ceil() * 10;
  }

  Widget _body(BuildContext context, AppState app, _ShoesData d) {
    final fg = context.fg;
    final foot = d.foot;
    final daily = FootData.fromFootMap(foot);
    final showLive = _live && _liveData != null;
    final map = showLive ? _liveData! : daily;
    final threshold = asD(foot['delta_t_threshold_c']) ?? 2.2;
    final frames = asM(d.latest['frames']);
    final feet = asM(foot['feet']);

    return ListView(
      padding: FgScaffold.pad(120),
      children: [
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text((showLive ? app.t('shoes.live_view') : app.t('shoes.heatmap')).toUpperCase(), style: T.display(34)),
          ),
          SourceTag(showLive ? 'simulated' : foot['source'] as String?),
        ]),
        const SizedBox(height: 4),
        MonoLabel(showLive
            ? '${hhmm(parseTs(_liveTs))} · ${app.t('shoes.live_hint')}'
            : '${foot['day']} · ${app.t('shoes.last_sync')} ${dayMonthTime(parseTs(foot['last_frame']))}'),
        const SizedBox(height: 12),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            Icon(Icons.sensors_rounded, color: _live ? fg.ok : fg.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.t('shoes.live_view'), style: T.body(18, weight: FontWeight.w700)),
                Text(app.t('shoes.live_hint'), style: T.body(14.5, color: fg.muted)),
              ]),
            ),
            Switch(value: _live, onChanged: _setLive),
          ]),
        ),
        const SizedBox(height: 12),
        if (!showLive && daily.isEmpty) ...[
          MessageCard(from: app.t('home.from_insoles'), body: app.t('shoes.no_data_today')),
          const SizedBox(height: 10),
          BigButton(label: app.t('shoes.sync_now'), icon: Icons.sync_rounded, onPressed: _syncNow),
          const SizedBox(height: 10),
        ],
        FootHeatMap(
          data: map,
          scaleKpa: showLive ? _liveScale(map) : 450,
          leftLabel: app.t('common.left').toUpperCase(),
          rightLabel: app.t('common.right').toUpperCase(),
        ),
        const SizedBox(height: 14),
        PressureLegend(scaleKpa: showLive ? _liveScale(map) : 450, label: app.t('shoes.legend_pressure')),
        const SizedBox(height: 6),
        MonoLabel(app.t('shoes.legend_temp'), size: 10.5),
        SectionLabel(app.t('shoes.delta_t')),
        for (final s in tempSites) _DeltaRow(site: s, value: map.deltaT[s], threshold: threshold),
        SectionLabel(app.t('shoes.per_shoe')),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final f in ['L', 'R']) ...[
            Expanded(
              child: _ShoeCard(
                foot: f,
                frame: asM(frames[f]),
                liveFrame: showLive ? asM(asM(_lastLive?['shoes'])[f]) : null,
                humidityToday: asD(asM(feet[f])['humidity_pct']),
              ),
            ),
            if (f == 'L') const SizedBox(width: 10),
          ],
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                MonoLabel(app.t('shoes.steps')),
                Text(fmtInt(foot['steps']), style: T.display(40)),
              ]),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                MonoLabel(app.t('shoes.wear_time')),
                Text('${fmtNum((asD(foot['wear_minutes']) ?? 0) / 60)} ${app.t('common.hours_short')}',
                    style: T.display(40), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 22),
        BigButton(
          label: app.t('shoes.send_test'),
          icon: Icons.upload_rounded,
          busy: _sending,
          onPressed: _sendTestFrame,
        ),
        const SizedBox(height: 10),
        BigButton(label: app.t('shoes.connect_title'), icon: Icons.bluetooth_searching_rounded, onPressed: _showConnect),
      ],
    );
  }
}

class _DeltaRow extends StatelessWidget {
  const _DeltaRow({required this.site, required this.value, required this.threshold});
  final String site;
  final double? value;
  final double threshold;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final v = value;
    final over = v != null && v.abs() > threshold;
    final maxScale = (threshold * 2).clamp(4.0, 10.0);
    final frac = v == null ? 0.0 : (v.abs() / maxScale).clamp(0.0, 1.0);
    final warmer = v == null || v.abs() < 0.05 ? '' : '${v > 0 ? app.t('common.left') : app.t('common.right')} ${app.t('shoes.warmer')}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(app.t('sites.$site'), style: T.body(18, weight: FontWeight.w700))),
          Text(v == null ? '—' : '${fmtSigned(v)} °C', style: T.mono(15, color: over ? fg.danger : fg.text, weight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return SizedBox(
            height: 14,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                  top: 4,
                  bottom: 4,
                  child: Container(decoration: BoxDecoration(color: fg.line, borderRadius: BorderRadius.circular(9)))),
              Positioned(
                left: 0,
                top: 4,
                bottom: 4,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: frac),
                  duration: const Duration(milliseconds: 700),
                  curve: Tok.easeStrong,
                  builder: (context, f, _) => Container(
                    width: w * f,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      color: over ? Tok.alert : Tok.thermalAt(f * 0.7),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: w * (threshold / maxScale) - 1,
                top: 0,
                bottom: 0,
                child: Container(width: 2, color: fg.text),
              ),
            ]),
          );
        }),
        const SizedBox(height: 4),
        Row(children: [
          MonoLabel(over ? app.t('shoes.above_limit') : app.t('shoes.within_limit'),
              color: over ? fg.danger : fg.muted, size: 10.5),
          const Spacer(),
          MonoLabel('${app.t('shoes.limit')} ${threshold.toStringAsFixed(1)} °C${warmer.isEmpty ? '' : ' · $warmer'}', size: 10.5),
        ]),
      ]),
    );
  }
}

class _ShoeCard extends StatelessWidget {
  const _ShoeCard({required this.foot, required this.frame, this.liveFrame, this.humidityToday});
  final String foot;
  final Map<String, dynamic> frame;
  final Map<String, dynamic>? liveFrame;
  final double? humidityToday;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final battery = asD(liveFrame?['battery_pct']) ?? asD(frame['battery_pct']);
    final humidity = asD(liveFrame?['humidity']) ?? humidityToday ?? asD(frame['humidity']);
    final ts = parseTs(frame['ts']);
    final fresh = ts != null && DateTime.now().difference(ts).inMinutes < 30;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Half-width card: stack the name above the source tag so neither wraps.
        Text(foot == 'L' ? app.t('common.left') : app.t('common.right'), style: T.serif(26), maxLines: 1),
        const SizedBox(height: 4),
        Row(children: [
          SourceTag(liveFrame != null ? 'simulated' : (frame['source'] as String?)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Icon(_batteryIcon(battery), size: 20, color: (battery ?? 100) < 20 ? fg.danger : fg.text),
          const SizedBox(width: 6),
          Text(battery == null ? '—' : '${battery.round()}%', style: T.body(18, weight: FontWeight.w700)),
        ]),
        MonoLabel(app.t('shoes.battery'), size: 10),
        const SizedBox(height: 8),
        Row(children: [
          Icon(Icons.water_drop_outlined, size: 20, color: fg.text),
          const SizedBox(width: 6),
          Text(humidity == null ? '—' : '${humidity.round()}%', style: T.body(18, weight: FontWeight.w700)),
        ]),
        MonoLabel(app.t('shoes.humidity'), size: 10),
        const SizedBox(height: 8),
        Row(children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(shape: BoxShape.circle, color: fresh ? fg.ok : fg.muted)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(fresh ? app.t('shoes.connected') : app.t('shoes.not_connected'),
                style: T.body(14.5, color: fg.muted), overflow: TextOverflow.ellipsis),
          ),
        ]),
        MonoLabel('${app.t('shoes.last_sync')} ${hhmm(ts)}', size: 10),
      ]),
    );
  }

  static IconData _batteryIcon(double? b) {
    if (b == null) return Icons.battery_unknown_rounded;
    if (b > 80) return Icons.battery_full_rounded;
    if (b > 50) return Icons.battery_5_bar_rounded;
    if (b > 20) return Icons.battery_3_bar_rounded;
    return Icons.battery_alert_rounded;
  }
}
