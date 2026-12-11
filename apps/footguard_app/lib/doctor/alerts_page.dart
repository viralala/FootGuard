import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/app_state.dart';
import '../util/format.dart';
import 'doc_kit.dart';
import 'patient_detail.dart';

/// Alerts inbox. Urgent first; acknowledge to say "seen", close when handled.
class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key});

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  String _status = 'open';
  String? _severity;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return DocAsync<Json>(
      key: ValueKey(_status),
      load: () => app.api.getMap('/api/doctor/alerts', query: {'status': _status}),
      builder: (context, data, reload) {
        final all = asL(data['alerts']);
        final shown = _severity == null ? all : all.where((a) => a['severity'] == _severity).toList();
        int count(String s) => all.where((a) => a['severity'] == s).length;
        return DocPage(
          eyebrow: 'Inbox · ${all.length} ${_status == 'all' ? 'total' : _status}',
          title: 'Alerts',
          onRefresh: reload,
          actions: [DocButton(label: 'Refresh', icon: Icons.refresh_rounded, onPressed: reload)],
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in const ['open', 'acknowledged', 'closed', 'all'])
                FilterPill(
                  label: s,
                  selected: _status == s,
                  onTap: () => setState(() {
                    _status = s;
                    _severity = null;
                  }),
                ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in const ['urgent', 'high', 'medium', 'low'])
                FilterPill(
                  label: s,
                  count: count(s),
                  color: severityColor(s),
                  selected: _severity == s,
                  onTap: () => setState(() => _severity = _severity == s ? null : s),
                ),
            ]),
            const SizedBox(height: 16),
            if (shown.isEmpty)
              EmptyState(
                title: _status == 'open' ? 'Inbox Zero' : 'Nothing Here',
                body: _status == 'open' ? 'No open alerts for your patients right now.' : 'No alerts with this filter.',
                icon: Icons.notifications_none_rounded,
              )
            else
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 1000 ? 2 : 1;
                final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final a in shown) SizedBox(width: w, child: AlertRow(alert: a, onChanged: reload)),
                ]);
              }),
          ],
        );
      },
    );
  }
}
