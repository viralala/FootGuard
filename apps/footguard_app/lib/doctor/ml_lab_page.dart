import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../util/download.dart';
import '../util/format.dart';
import '../widgets/cards.dart';
import '../widgets/chips.dart';
import '../widgets/scaffold.dart';
import 'doc_kit.dart';

const _kinds = [
  ('isolation_forest', 'Isolation Forest', 'Unsupervised · learns "usual" per patient, no labels needed'),
  ('random_forest', 'Random Forest', 'Supervised · needs a label column'),
  ('xgboost', 'XGBoost', 'Supervised · needs a label column'),
];

/// Upload → data-quality report → train → compare → activate → predict.
/// All metrics are on whatever data is uploaded (simulated in the demo); none of it is clinical validation.
class MlLabPage extends StatefulWidget {
  const MlLabPage({super.key});

  @override
  State<MlLabPage> createState() => _MlLabPageState();
}

class _MlLabPageState extends State<MlLabPage> {
  String _datasetId = 'seed';
  String _datasetName = 'Demo database (simulated insole history)';
  Json? _upload; // response of /api/ml/upload
  String? _busy; // which action is running
  String? _error;
  bool _activate = true;
  Json? _trained; // response of /api/ml/train
  Json? _prediction;
  String? _predictModel; // null = active model
  int _modelsVersion = 0;

  AppState get _app => context.read<AppState>();

  Future<void> _run(String tag, Future<void> Function() f) async {
    setState(() {
      _busy = tag;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _downloadSample() => _run('download', () async {
        final bytes = await _app.api.getBytes('/api/ml/sample-dataset', query: {'fmt': 'daily'});
        final saved = await saveBytes(bytes, 'footguard_sim_daily_features.csv');
        if (mounted) {
          toast(context, saved ? 'Sample CSV downloaded (${(bytes.length / 1024).round()} KB)' : 'Downloaded ${bytes.length} bytes');
        }
      });

  Future<void> _uploadBytes(List<int> bytes, String name) async {
    final r = asM(await _app.api.upload('/api/ml/upload', bytes, name));
    if (!mounted) return;
    setState(() {
      _upload = r;
      _datasetId = r['dataset_id'] as String;
      _datasetName = '${r['filename']}${r['is_synthetic'] == true ? ' · synthetic' : ''}';
      _trained = null;
      _prediction = null;
    });
    toast(context, 'Uploaded ${r['filename']}: ${asM(r['data_quality'])['patient_days']} patient-days');
  }

  Future<void> _uploadServerSample() => _run('sample', () async {
        final bytes = await _app.api.getBytes('/api/ml/sample-dataset', query: {'fmt': 'daily'});
        await _uploadBytes(bytes, 'footguard_sim_daily_features.csv');
      });

  Future<void> _pickAndUpload() => _run('pick', () async {
        final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['csv', 'xlsx', 'xls']);
        if (f == null) return;
        final bytes = await f.readAsBytes();
        if (bytes.length > 50 * 1024 * 1024) throw ApiException('File too large (50 MB max).');
        await _uploadBytes(bytes, f.name);
      });

  void _useSeed() => setState(() {
        _datasetId = 'seed';
        _datasetName = 'Demo database (simulated insole history)';
        _upload = null;
        _trained = null;
        _prediction = null;
      });

  Future<void> _train(String kind) => _run('train:$kind', () async {
        final r = asM(await _app.api.post(
            '/api/ml/train', {'dataset_id': _datasetId, 'kind': kind, 'activate': _activate}, const Duration(seconds: 180)));
        if (!mounted) return;
        setState(() {
          _trained = r;
          _modelsVersion++;
        });
        toast(context, 'Trained ${asM(r['model'])['version']}${_activate && kind == 'isolation_forest' ? ' (active)' : ''}');
      });

  Future<void> _predict() => _run('predict', () async {
        final body = {'dataset_id': _datasetId, 'model_version': _predictModel};
        final r = asM(await _app.api.post('/api/ml/predict', body, const Duration(seconds: 120)));
        if (mounted) setState(() => _prediction = r);
      });

  Future<void> _activateModel(int id) => _run('activate:$id', () async {
        await _app.api.post('/api/ml/models/$id/activate');
        if (!mounted) return;
        setState(() => _modelsVersion++);
        toast(context, 'Model activated');
      });

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final canTrain = asM(_upload?['can_train']);
    return DocPage(
      eyebrow: 'Model workbench · simulated data · not clinical validation',
      title: 'ML Lab',
      children: [
        MessageCard(
          from: 'FROM: FOOTGUARD · METHOD',
          body: 'Every patient is compared with their own last 28 days. Train and test sets are split by patient, so a '
              'model is always scored on people it has never seen. Rules always win over the model, and every flag goes '
              'to a clinician. Numbers below describe this dataset only.',
          tone: CardTone.violet,
        ),
        if (_error != null) ...[const SizedBox(height: 12), InlineError(message: _error!, onRetry: () => setState(() => _error = null))],

        // 1. Dataset
        const SectionLabel('1 · Dataset'),
        Panel(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              MonoLabel('Current dataset'),
              Tag(_datasetId == 'seed' ? 'seed' : 'id $_datasetId', color: Tok.series[1]),
            ]),
            const SizedBox(height: 6),
            Text(_datasetName, style: T.serif(26, color: fg.text)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              DocButton(
                  label: 'Choose CSV / XLSX',
                  icon: Icons.upload_file_rounded,
                  tone: DocTone.primary,
                  busy: _busy == 'pick',
                  onPressed: _busy == null ? _pickAndUpload : null),
              DocButton(
                  label: 'Upload server sample',
                  icon: Icons.cloud_upload_rounded,
                  busy: _busy == 'sample',
                  onPressed: _busy == null ? _uploadServerSample : null),
              DocButton(
                  label: 'Download sample CSV',
                  icon: Icons.download_rounded,
                  busy: _busy == 'download',
                  onPressed: _busy == null ? _downloadSample : null),
              DocButton(
                  label: 'Use demo database',
                  icon: Icons.storage_rounded,
                  tone: DocTone.ghost,
                  onPressed: _busy == null && _datasetId != 'seed' ? _useSeed : null),
            ]),
            const SizedBox(height: 10),
            Text('Accepted: daily feature rows (patient_id, day, features…, optional label) or raw insole frames '
                '(patient_id, ts, shoe, p_*, t_*). A patient_id column is required.',
                style: T.body(14, color: fg.muted)),
          ]),
        ),
        if (_upload != null) ...[
          const SectionLabel('Data-quality report'),
          _QualityReport(r: asM(_upload!['data_quality'])),
        ],

        // 2. Train
        const SectionLabel('2 · Train'),
        Panel(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Switch(value: _activate, onChanged: (v) => setState(() => _activate = v)),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Activate after training (only an anomaly model drives the live assessments)',
                    style: T.body(15, color: fg.text)),
              ),
            ]),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 840 ? 3 : 1;
              final w = (c.maxWidth - 10 * (cols - 1)) / cols;
              return Wrap(spacing: 10, runSpacing: 10, children: [
                for (final k in _kinds)
                  SizedBox(
                    width: w,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: fg.surface2,
                        borderRadius: BorderRadius.circular(Tok.rCard),
                        border: Border.all(color: fg.line),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(k.$2, style: T.serif(24, color: fg.text)),
                        const SizedBox(height: 4),
                        Text(k.$3, style: T.body(13.5, color: fg.muted, height: 1.25)),
                        const SizedBox(height: 10),
                        DocButton(
                          label: 'Train',
                          icon: Icons.play_arrow_rounded,
                          tone: DocTone.primary,
                          dense: true,
                          busy: _busy == 'train:${k.$1}',
                          onPressed: _busy == null && (_upload == null || canTrain[k.$1] != false) ? () => _train(k.$1) : null,
                        ),
                        if (_upload != null && canTrain[k.$1] == false)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: MonoLabel('needs a label column', size: 9.5, color: Tok.review),
                          ),
                      ]),
                    ),
                  ),
              ]);
            }),
          ]),
        ),
        if (_trained != null) ...[
          const SectionLabel('Metrics · held-out patients'),
          _Metrics(r: _trained!),
        ],

        // 3. Registry
        const SectionLabel('3 · Model registry'),
        _Registry(
          key: ValueKey(_modelsVersion),
          busy: _busy,
          onActivate: _activateModel,
        ),

        // 4. Predict
        const SectionLabel('4 · Predict · latest day of each patient vs their own baseline'),
        Panel(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _ModelPicker(
                key: ValueKey('picker$_modelsVersion'),
                value: _predictModel,
                onChanged: (v) => setState(() => _predictModel = v),
              ),
              DocButton(
                  label: 'Run predict',
                  icon: Icons.insights_rounded,
                  tone: DocTone.primary,
                  busy: _busy == 'predict',
                  onPressed: _busy == null ? _predict : null),
              Tag('dataset: ${_datasetId == 'seed' ? 'seed' : _datasetId}'),
            ]),
            if (_prediction != null) ...[
              const SizedBox(height: 14),
              _Predictions(r: _prediction!),
            ],
          ]),
        ),
      ],
    );
  }
}

class _QualityReport extends StatelessWidget {
  const _QualityReport({required this.r});
  final Json r;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final range = r['date_range'] is List ? (r['date_range'] as List).join(' → ') : '—';
    final missing = asM(r['missing_pct_features']).entries.map((e) => (e.key, asD(e.value) ?? 0)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    final avgMissing = missing.isEmpty ? null : missing.fold<double>(0, (s, e) => s + e.$2) / missing.length;
    final oor = asM(r['out_of_range_values_removed']);
    final oorTotal = oor.values.fold<int>(0, (s, v) => s + (asI(v) ?? 0));
    final labels = asM(r['label_distribution']);
    final dpp = asM(r['days_per_patient']);
    final warnings = (r['warnings'] as List?)?.map((e) => e.toString()).toList() ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 10, runSpacing: 10, children: [
        Kpi(label: 'Rows in', value: fmtInt(r['rows_in']), sub: '${r['format'] ?? ''}'),
        Kpi(label: 'Patients', value: fmtInt(r['patients'])),
        Kpi(label: 'Patient-days', value: fmtInt(r['patient_days']),
            sub: dpp.isEmpty ? null : 'min ${dpp['min']} · median ${fmtNum(dpp['median'], digits: 0)} · max ${dpp['max']} days'),
        Kpi(label: 'Date range', value: _span(r['date_range']), sub: range, width: 230),
        Kpi(label: 'Missing (avg)', value: avgMissing == null ? '—' : '${avgMissing.toStringAsFixed(1)}%',
            color: (avgMissing ?? 0) > 20 ? Tok.review : null),
        Kpi(label: 'Out-of-range removed', value: fmtInt(oorTotal), sub: oor.isEmpty ? 'none' : oor.keys.take(3).join(', ')),
        Kpi(label: 'Duplicates removed', value: fmtInt(r['duplicates_removed'])),
        Kpi(
          label: 'Labels',
          value: labels.isEmpty ? 'none' : '${labels['1'] ?? 0} / ${(asI(labels['0']) ?? 0) + (asI(labels['1']) ?? 0)}',
          sub: labels.isEmpty ? 'unsupervised only' : 'positive / total · column "${r['label_column']}"',
          width: 210,
        ),
      ]),
      if (warnings.isNotEmpty) ...[
        const SizedBox(height: 12),
        for (final w in warnings)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Panel(
              color: Tok.review.withValues(alpha: 0.08),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(children: [
                const Icon(Icons.warning_amber_rounded, color: Tok.review, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(w, style: T.body(14.5, color: fg.text, height: 1.3))),
              ]),
            ),
          ),
      ],
      if (missing.isNotEmpty) ...[
        const SizedBox(height: 12),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MonoLabel('Missing % per feature (worst first)', size: 10.5),
            const SizedBox(height: 10),
            Wrap(spacing: 18, runSpacing: 6, children: [
              for (final m in missing.take(12))
                SizedBox(
                  width: 250,
                  child: Row(children: [
                    SizedBox(width: 120, child: Text(m.$1, style: T.mono(10.5, color: fg.text, spacing: 0), overflow: TextOverflow.ellipsis)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: m.$2 / 100,
                          minHeight: 6,
                          backgroundColor: fg.line,
                          color: m.$2 > 50 ? Tok.alert : (m.$2 > 10 ? Tok.review : Tok.mint),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(width: 44, child: Text('${m.$2.toStringAsFixed(0)}%', style: T.mono(10.5, color: fg.muted, spacing: 0))),
                  ]),
                ),
            ]),
          ]),
        ),
      ],
    ]);
  }
}

String _span(dynamic range) {
  if (range is! List || range.length != 2) return '—';
  final a = DateTime.tryParse('${range[0]}'), b = DateTime.tryParse('${range[1]}');
  if (a == null || b == null) return '—';
  return '${b.difference(a).inDays + 1} days';
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.r});
  final Json r;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final m = asM(r['metrics']);
    final model = asM(r['model']);
    final test = m['test'] != null ? asM(m['test']) : asM(m['vs_labels']);
    final cm = test['confusion_matrix'] is List ? test['confusion_matrix'] as List : null;
    final gk = asM(m['group_kfold_roc_auc']);
    final top = asL(m['top_features']);
    String f3(dynamic v) => asD(v) == null ? '—' : asD(v)!.toStringAsFixed(3);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        Tag(model['version']?.toString() ?? '', color: Tok.series[1]),
        Tag(model['kind']?.toString() ?? ''),
        if (model['is_active'] == true) const Tag('active', color: Tok.mint),
        Tag(m['split']?.toString() ?? ''),
      ]),
      const SizedBox(height: 12),
      if (test.isEmpty)
        const EmptyState(
            title: 'No Labelled Test Set',
            body: 'This dataset has no label column, so only the anomaly rate can be reported.',
            icon: Icons.label_off_outlined)
      else
        Wrap(spacing: 10, runSpacing: 10, children: [
          Kpi(label: 'ROC-AUC', value: f3(test['roc_auc'])),
          Kpi(label: 'PR-AUC', value: f3(test['pr_auc'])),
          Kpi(label: 'F1', value: f3(test['f1'])),
          Kpi(label: 'Precision', value: f3(test['precision'])),
          Kpi(label: 'Recall', value: f3(test['recall'])),
          Kpi(
              label: 'Train / test patients',
              value: '${m['train_patients'] ?? '—'} / ${m['test_patients'] ?? '—'}',
              sub: '${m['train_rows'] ?? '—'} / ${m['test_rows'] ?? '—'} rows'),
          if (gk.isNotEmpty)
            Kpi(label: 'Group k-fold AUC', value: f3(gk['mean']), sub: '± ${f3(gk['std'])} · ${gk['folds']} folds by patient', width: 200),
          if (m['test_anomaly_rate'] != null) Kpi(label: 'Test anomaly rate', value: pct(asD(m['test_anomaly_rate'])! * 100, digits: 1)),
        ]),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, c) {
        final side = c.maxWidth >= 820;
        final matrix = cm == null ? const SizedBox() : _Confusion(cm: cm);
        final bars = top.isEmpty ? const SizedBox() : _TopFeatures(top: top);
        if (side) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 330, child: matrix),
            const SizedBox(width: 14),
            Expanded(child: bars),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [matrix, const SizedBox(height: 12), bars]);
      }),
      if ((test['note'] as String?) != null) ...[
        const SizedBox(height: 10),
        Text(test['note'] as String, style: T.body(14, color: fg.muted)),
      ],
      const SizedBox(height: 10),
      Panel(
        color: Tok.review.withValues(alpha: 0.08),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(children: [
          const Icon(Icons.info_outline_rounded, color: Tok.review, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(r['disclaimer'] as String? ?? '', style: T.body(14.5, color: fg.text))),
        ]),
      ),
    ]);
  }
}

class _Confusion extends StatelessWidget {
  const _Confusion({required this.cm});
  final List cm;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    int v(int r, int c) => asI((cm[r] as List)[c]) ?? 0;
    final maxV = [v(0, 0), v(0, 1), v(1, 0), v(1, 1)].reduce(math.max).clamp(1, 1 << 30);
    Widget cell(int r, int c, String label) {
      final good = r == c;
      final x = v(r, c);
      final base = good ? Tok.mint : Tok.alert;
      return Expanded(
        child: Container(
          height: 78,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: base.withValues(alpha: 0.08 + 0.35 * (x / maxV)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: base.withValues(alpha: 0.5)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$x', style: T.serif(30, color: fg.text)),
            Text(label, style: T.mono(9.5, color: fg.muted)),
          ]),
        ),
      );
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MonoLabel('Confusion matrix (test)', size: 10.5),
        const SizedBox(height: 4),
        MonoLabel('rows = true · cols = predicted', size: 9),
        const SizedBox(height: 8),
        Row(children: [cell(0, 0, 'TRUE NEG'), cell(0, 1, 'FALSE POS')]),
        Row(children: [cell(1, 0, 'FALSE NEG'), cell(1, 1, 'TRUE POS')]),
      ]),
    );
  }
}

class _TopFeatures extends StatelessWidget {
  const _TopFeatures({required this.top});
  final List<Json> top;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final maxI = top.map((e) => asD(e['importance']) ?? 0).fold<double>(0, math.max);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MonoLabel('Top features (importance)', size: 10.5),
        const SizedBox(height: 10),
        for (var i = 0; i < top.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(children: [
              Expanded(
                flex: 5,
                child: Text(top[i]['label']?.toString() ?? top[i]['feature']?.toString() ?? '',
                    style: T.body(13.5, color: fg.text, height: 1.2), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 6,
                child: LayoutBuilder(builder: (context, c) {
                  final f = maxI <= 0 ? 0.0 : (asD(top[i]['importance']) ?? 0) / maxI;
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: f),
                      duration: Duration(milliseconds: 700 + 60 * i),
                      curve: Tok.easeStrong,
                      builder: (context, t, _) => Container(
                        width: math.max(2, c.maxWidth * t),
                        height: 12,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [Tok.series[4], Tok.thermalAt(0.3 + 0.7 * f)]),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 48, child: Text(fmtNum(top[i]['importance'], digits: 3), style: T.mono(10.5, color: fg.muted, spacing: 0))),
            ]),
          ),
      ]),
    );
  }
}

class _Registry extends StatelessWidget {
  const _Registry({super.key, required this.busy, required this.onActivate});
  final String? busy;
  final Future<void> Function(int id) onActivate;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    return DocAsync<List<Json>>(
      load: () => app.api.getList('/api/ml/models'),
      builder: (context, models, reload) {
        if (models.isEmpty) return const EmptyState(title: 'No Models Yet', icon: Icons.model_training_rounded);
        return DocTable(
          columns: const ['Version', 'Kind', 'Dataset', 'Quality', 'Key metric', ''],
          flex: const [5, 3, 4, 2, 2, 2],
          minWidth: 860,
          rows: [
            for (final m in models)
              [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  cellText(context, m['version']?.toString() ?? '', mono: true, maxLines: 2),
                  MonoLabel(dayMonthTime(parseTs(m['created_at'])), size: 9),
                ]),
                Wrap(spacing: 4, runSpacing: 4, children: [
                  Tag(m['kind']?.toString() ?? ''),
                  if (m['is_active'] == true) const Tag('active', color: Tok.mint),
                ]),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  cellText(context, m['dataset_name']?.toString() ?? '', maxLines: 2),
                  if (m['is_synthetic'] == true) MonoLabel('synthetic', size: 9, color: Tok.watch),
                ]),
                cellText(context, '${asM(m['data_quality'])['patients'] ?? '—'} pts', mono: true, color: fg.muted),
                cellText(context, _keyMetric(asM(m['metrics'])), mono: true),
                m['is_active'] == true
                    ? MonoLabel('in use', size: 10, color: fg.isDark ? Tok.mint : const Color(0xFF0C7A45))
                    : DocButton(
                        label: 'Activate',
                        dense: true,
                        busy: busy == 'activate:${m['id']}',
                        onPressed: busy == null ? () => onActivate(asI(m['id'])!) : null,
                      ),
              ],
          ],
        );
      },
    );
  }

  static String _keyMetric(Json m) {
    final t = m['test'] != null ? asM(m['test']) : asM(m['vs_labels']);
    final auc = asD(t['roc_auc']);
    return auc == null ? '—' : 'AUC ${auc.toStringAsFixed(3)}';
  }
}

class _ModelPicker extends StatelessWidget {
  const _ModelPicker({super.key, required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder<List<Json>>(
      future: app.api.getList('/api/ml/models'),
      builder: (context, snap) {
        final models = snap.data ?? const [];
        final valid = value == null || models.any((m) => m['version'] == value);
        return ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 260, maxWidth: 420),
          child: DropdownButtonFormField<String?>(
            initialValue: valid ? value : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Model', isDense: true),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Active anomaly model')),
              for (final m in models)
                DropdownMenuItem<String?>(
                    value: m['version'] as String?, child: Text('${m['version']}', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: onChanged,
          ),
        );
      },
    );
  }
}

class _Predictions extends StatelessWidget {
  const _Predictions({required this.r});
  final Json r;

  @override
  Widget build(BuildContext context) {
    final fg = context.fg;
    final preds = asL(r['predictions'])..sort((a, b) => (b['flagged'] == true ? 1 : 0).compareTo(a['flagged'] == true ? 1 : 0));
    final flagged = preds.where((p) => p['flagged'] == true).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        Tag('model ${r['model']}', color: Tok.series[1]),
        Tag(r['kind']?.toString() ?? ''),
        Tag('$flagged of ${preds.length} flagged', color: flagged > 0 ? Tok.alert : null),
      ]),
      const SizedBox(height: 10),
      DocTable(
        columns: const ['Patient', 'Day', 'Flag', 'Score / P', 'Why (personal z)'],
        flex: const [2, 2, 2, 2, 7],
        minWidth: 820,
        highlight: (i) => preds[i]['flagged'] == true,
        rows: [
          for (final p in preds)
            [
              cellText(context, '${p['patient_id']}', mono: true, bold: true),
              cellText(context, '${p['day']}', mono: true, color: fg.muted),
              p['flagged'] == true ? const Tag('review', color: Tok.alert) : const Tag('usual'),
              cellText(context, p['probability'] != null ? 'P ${fmtNum(p['probability'], digits: 3)}' : fmtNum(p['anomaly_score'], digits: 3), mono: true),
              asL(p['explanation']).isEmpty
                  ? cellText(context, 'nothing ≥ 2 spreads from usual', color: fg.muted)
                  : Wrap(spacing: 6, runSpacing: 4, children: [
                      for (final e in asL(p['explanation']))
                        Tag('${e['label']} ${fmtSigned(e['z'])}', color: (asD(e['z'])?.abs() ?? 0) >= 4 ? Tok.alert : Tok.review),
                    ]),
            ],
        ],
      ),
      const SizedBox(height: 8),
      Text(r['note'] as String? ?? '', style: T.body(14, color: fg.muted)),
    ]);
  }
}
