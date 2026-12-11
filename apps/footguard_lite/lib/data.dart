import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'strings.dart';
import 'theme.dart';
import 'vision.dart';

enum Flag {
  ok(green, Icons.check_rounded, 'ok'),
  check(amber, Icons.priority_high_rounded, 'check'),
  urgent(red, Icons.warning_amber_rounded, 'urgent');

  const Flag(this.color, this.icon, this.key);
  final Color color;
  final IconData icon;
  final String key;
}

/// Simulated insole readings for the demo patient.
/// Order of points: big toe, forefoot, heel.
const leftTemp = [30.4, 33.1, 30.2];
const rightTemp = [30.1, 30.6, 30.0];

/// Peak pressure in kPa: toe, inner ball, mid ball, outer ball, arch, heel.
const leftPressure = [140, 265, 190, 150, 60, 210];
const rightPressure = [130, 180, 170, 140, 55, 200];
const sugar = 148;
const steps = 4210;

double get heatGap {
  var worst = 0.0;
  for (var i = 0; i < leftTemp.length; i++) {
    final d = (leftTemp[i] - rightTemp[i]).abs();
    if (d > worst) worst = d;
  }
  return worst;
}

/// Rules always run on top of the model: a red-flag symptom is urgent
/// whatever the photo says.
Flag triage({required double score, required bool pain, required bool fever, required bool pus, double heat = 0}) {
  if (pus || fever || score >= 0.8) return Flag.urgent;
  if (score >= 0.4 || pain || heat >= 2.2) return Flag.check;
  return Flag.ok;
}

class Report {
  Report({
    required this.id,
    required this.patient,
    required this.age,
    required this.time,
    required this.flag,
    required this.score,
    this.redness = 0,
    this.heat = 0,
    this.goodPhoto = true,
    this.pain = false,
    this.fever = false,
    this.pus = false,
    this.image,
    this.box,
    this.sent = false,
    this.reply,
  });

  final String id, patient;
  final int age;
  final DateTime time;
  final Flag flag;
  final double score, redness, heat;
  final bool goodPhoto, pain, fever, pus;

  /// A file path, or an `assets/...` path.
  final String? image;

  /// Where the model looked: left, top, size as fractions of the photo.
  final List<double>? box;

  bool sent;
  String? reply;

  String get headline {
    if (score >= 0.8) return t('wound');
    if (flag == Flag.urgent) return t('sign');
    if (score >= 0.4) return t('maybe');
    if (pain) return t('sign');
    if (heat >= 2.2) return t('heat');
    return t('clear');
  }

  List<String> get symptoms => [if (pain) t('pain'), if (fever) t('fever'), if (pus) t('pus')];

  /// The AI summary plus the data, as plain text for sharing.
  String get summary => [
        'FootGuard · $patient, $age',
        '${t(flag.key).toUpperCase()}. $headline',
        '${t('ai')}: ${(score * 100).round()}%',
        '${t('red')}: ${(redness * 100).round()}%',
        '${t('temp')}: ${heat.toStringAsFixed(1)} °C',
        '${t('symptoms')}: ${symptoms.isEmpty ? t('none') : symptoms.join(', ')}',
        '${t('sugar')}: $sugar mg/dL',
        if (reply != null) '${t('doctor')}: ${t(reply!)}',
        t('notdx'),
      ].join('\n');

  Map<String, dynamic> toJson() => {
        'id': id,
        'patient': patient,
        'age': age,
        'time': time.toIso8601String(),
        'flag': flag.index,
        'score': score,
        'redness': redness,
        'heat': heat,
        'goodPhoto': goodPhoto,
        'pain': pain,
        'fever': fever,
        'pus': pus,
        'image': image,
        'box': box,
        'sent': sent,
        'reply': reply,
      };

  factory Report.fromJson(Map<String, dynamic> j) => Report(
        id: j['id'] as String,
        patient: j['patient'] as String,
        age: j['age'] as int,
        time: DateTime.parse(j['time'] as String),
        flag: Flag.values[j['flag'] as int],
        score: (j['score'] as num).toDouble(),
        redness: (j['redness'] as num).toDouble(),
        heat: (j['heat'] as num).toDouble(),
        goodPhoto: j['goodPhoto'] as bool,
        pain: j['pain'] as bool,
        fever: j['fever'] as bool,
        pus: j['pus'] as bool,
        image: j['image'] as String?,
        box: (j['box'] as List?)?.map((e) => (e as num).toDouble()).toList(),
        sent: j['sent'] as bool,
        reply: j['reply'] as String?,
      );
}

const me = 'Ramesh Patil';
const myAge = 58;

class Store extends ChangeNotifier {
  late String _dir;

  File get _file => File('$_dir/reports.json');
  List<Report> reports = [];

  List<Report> get mine => reports.where((r) => r.patient == me).toList();

  /// What the doctor sees: sent reports, most serious first.
  List<Report> get inbox => reports.where((r) => r.sent).toList()
    ..sort((a, b) {
      final byFlag = b.flag.index.compareTo(a.flag.index);
      return byFlag != 0 ? byFlag : b.time.compareTo(a.time);
    });

  Future<void> load() async {
    _dir = await filesDir();
    reports = _seed();
    try {
      if (await _file.exists()) {
        final saved = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
        language = saved['language'] as int;
        reports = (saved['reports'] as List).map((e) => Report.fromJson(e as Map<String, dynamic>)).toList();
      }
    } on FormatException {
      // A half-written file: start the demo again.
    }
  }

  void add(Report r) {
    reports.insert(0, r);
    _save();
  }

  void send(Report r) {
    r.sent = true;
    _save();
  }

  void reply(Report r, String key) {
    r.reply = key;
    _save();
  }

  void nextLanguage() {
    language = (language + 1) % languageNames.length;
    _save();
  }

  Future<void> reset() async {
    reports = _seed();
    await _save();
  }

  Future<void> _save() async {
    notifyListeners();
    await _file.writeAsString(jsonEncode({'language': language, 'reports': reports.map((r) => r.toJson()).toList()}));
  }

  /// Other demo patients, so the doctor view is not empty.
  List<Report> _seed() {
    final now = DateTime.now();
    Report r(String id, String name, int age, int hours, double score, {bool pain = false, double heat = 0.4, String? image, String? reply}) => Report(
          id: id,
          patient: name,
          age: age,
          time: now.subtract(Duration(hours: hours)),
          flag: triage(score: score, pain: pain, fever: false, pus: false, heat: heat),
          score: score,
          heat: heat,
          pain: pain,
          image: image,
          sent: true,
          reply: reply,
        );
    return [
      r('s1', 'Sunita Jadhav', 64, 2, 0.93, pain: true, image: 'assets/samples/wound.jpg'),
      r('s2', 'Imran Shaikh', 51, 5, 0.12, heat: 2.6),
      r('s3', 'Lata Kulkarni', 70, 26, 0.04, image: 'assets/samples/healthy.jpg', reply: 'fine'),
    ];
  }
}

final store = Store();

/// Keeps a copy of a photo, so reports survive an app restart.
Future<String> keepPhoto(String path, String id) async {
  final copy = '${await filesDir()}/$id.jpg';
  await File(path).copy(copy);
  return copy;
}
