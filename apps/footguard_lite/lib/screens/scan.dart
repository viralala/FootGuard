import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data.dart';
import '../strings.dart';
import '../theme.dart';
import '../vision.dart';
import '../widgets.dart';
import 'report.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  CameraController? camera;
  var busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    CameraController? c;
    try {
      final all = await availableCameras();
      final back = all.firstWhere((a) => a.lensDirection == CameraLensDirection.back, orElse: () => all.first);
      c = CameraController(back, ResolutionPreset.high, enableAudio: false);
      await c.initialize();
      if (!mounted) return c.dispose();
      setState(() => camera = c);
    } catch (_) {
      // No camera or no permission: gallery and sample still work.
      await c?.dispose();
    }
  }

  @override
  void dispose() {
    camera?.dispose();
    super.dispose();
  }

  Future<void> _use(Future<String?> Function() source) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final path = await source();
      if (path == null) return;
      final result = await analyse(path);
      if (!mounted) return;
      if (result.problem != null && !await _useAnyway(result.problem!)) return;
      if (!mounted) return;
      await Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => SymptomPage(result)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> _useAnyway(String problem) async =>
      await showModalBottomSheet<bool>(
        context: context,
        builder: (sheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(gap),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.info_outline_rounded, size: 56, color: amber),
              const SizedBox(height: 16),
              Text(t(problem), style: big, textAlign: TextAlign.center),
              const SizedBox(height: 28),
              FilledButton(onPressed: () => Navigator.pop(sheet, false), child: Text(t('retake'))),
              const SizedBox(height: 8),
              TextButton(onPressed: () => Navigator.pop(sheet, true), child: Text(t('anyway'))),
            ]),
          ),
        ),
      ) ??
      false;

  Future<String?> _shoot() async => (await camera!.takePicture()).path;
  Future<String?> _pick() async => (await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000))?.path;

  Future<void> _sample() async {
    final name = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(gap),
          child: Row(children: [
            for (final name in ['wound', 'healthy']) ...[
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pop(sheet, name),
                  child: ClipRRect(borderRadius: BorderRadius.circular(24), child: AspectRatio(aspectRatio: 1, child: Image.asset('assets/samples/$name.jpg', fit: BoxFit.cover))),
                ),
              ),
              if (name == 'wound') const SizedBox(width: 16),
            ],
          ]),
        ),
      ),
    );
    if (name != null) await _use(() => sampleFile(name));
  }

  @override
  Widget build(BuildContext context) {
    final c = camera;
    return Scaffold(
      backgroundColor: ink,
      appBar: AppBar(backgroundColor: ink, foregroundColor: Colors.white),
      body: SafeArea(
        child: Column(children: [
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: gap),
            child: Text(t(busy ? 'reading' : 'fill'), style: big.copyWith(color: Colors.white), textAlign: TextAlign.center),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(fit: StackFit.expand, children: [
                  if (c == null)
                    const ColoredBox(color: Colors.white10, child: Icon(Icons.no_photography_outlined, color: Colors.white38, size: 64))
                  else
                    // Cover the square with the preview's centre.
                    FittedBox(
                      fit: BoxFit.cover,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(width: c.value.previewSize!.height, height: c.value.previewSize!.width, child: CameraPreview(c)),
                    ),
                  if (busy) const ColoredBox(color: Colors.black54, child: Center(child: CircularProgressIndicator(color: Colors.white))),
                ]),
              ),
            ),
          ),
          const Spacer(),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _Side(icon: Icons.photo_library_outlined, label: t('gallery'), onTap: () => _use(_pick)),
            Semantics(
              button: true,
              label: t('scan'),
              child: GestureDetector(
                onTap: c == null ? null : () => _use(_shoot),
                child: Container(
                  width: 88,
                  height: 88,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                  child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: c == null ? Colors.white24 : Colors.white)),
                ),
              ),
            ),
            _Side(icon: Icons.image_outlined, label: t('sample'), onTap: _sample),
          ]),
          const SizedBox(height: 32),
        ]),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 90,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(children: [
              Icon(icon, color: Colors.white, size: 30),
              const SizedBox(height: 6),
              Text(label, style: muted.copyWith(color: Colors.white70, fontSize: 13)),
            ]),
          ),
        ),
      );
}

/// Three yes/no taps before the result. The photo cannot show fever or pain.
class SymptomPage extends StatefulWidget {
  const SymptomPage(this.analysis, {super.key});
  final Analysis analysis;

  @override
  State<SymptomPage> createState() => _SymptomPageState();
}

class _SymptomPageState extends State<SymptomPage> {
  final yes = <String>{};
  var saving = false;

  Future<void> _finish() async {
    setState(() => saving = true);
    final a = widget.analysis;
    final id = 'r${DateTime.now().millisecondsSinceEpoch}';
    final report = Report(
      id: id,
      patient: me,
      age: myAge,
      time: DateTime.now(),
      flag: triage(score: a.score, pain: yes.contains('pain'), fever: yes.contains('fever'), pus: yes.contains('pus'), heat: heatGap),
      score: a.score,
      redness: a.redness,
      heat: heatGap,
      goodPhoto: a.problem == null,
      pain: yes.contains('pain'),
      fever: yes.contains('fever'),
      pus: yes.contains('pus'),
      image: await keepPhoto(a.path, id),
      box: a.box,
    );
    store.add(report);
    if (!mounted) return;
    await Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ReportPage(report)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(gap),
            children: [
              Text(t('any'), style: title),
              const SizedBox(height: 40),
              for (final (key, icon) in [('pain', Icons.bolt_rounded), ('fever', Icons.thermostat_rounded), ('pus', Icons.water_drop_outlined)]) ...[
                Panel(
                  color: yes.contains(key) ? brand : Colors.white,
                  onTap: () => setState(() => yes.contains(key) ? yes.remove(key) : yes.add(key)),
                  child: Row(children: [
                    Icon(icon, size: 32, color: yes.contains(key) ? Colors.white : ink),
                    const SizedBox(width: 18),
                    Expanded(child: Text(t(key), style: big.copyWith(color: yes.contains(key) ? Colors.white : ink))),
                    Icon(yes.contains(key) ? Icons.check_circle_rounded : Icons.circle_outlined, color: yes.contains(key) ? Colors.white : soft),
                  ]),
                ),
                const SizedBox(height: 16),
              ],
              const SizedBox(height: 24),
              FilledButton(onPressed: saving ? null : _finish, child: Text(t('next'))),
            ],
          ),
        ),
      );
}
