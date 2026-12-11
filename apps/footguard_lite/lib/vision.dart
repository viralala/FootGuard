import 'dart:io';

import 'package:flutter/services.dart';

const _native = MethodChannel('footguard');

class Analysis {
  Analysis({
    required this.path,
    required this.score,
    required this.redness,
    required this.skin,
    required this.light,
    required this.sharp,
    this.box,
  });

  /// The square photo that was analysed.
  final String path;
  final double score, redness, skin, light, sharp;
  final List<double>? box;

  /// A string key when the photo is not usable, else null.
  String? get problem {
    if (light < 45) return 'dark';
    if (skin < 0.12) return 'noskin';
    if (sharp < 6) return 'blur';
    return null;
  }
}

/// App-private folder for saved reports and photos.
Future<String> filesDir() async => (await _native.invokeMethod<String>('filesDir'))!;

var _modelLoaded = false;

/// OpenCV on the phone (see MainActivity.kt): quality checks, then the
/// fine-tuned model through OpenCV DNN. Nothing leaves the device.
Future<Analysis> analyse(String photo) async {
  if (!_modelLoaded) {
    final model = await rootBundle.load('assets/model/dfu.onnx');
    await _native.invokeMethod('loadModel', model.buffer.asUint8List(model.offsetInBytes, model.lengthInBytes));
    _modelLoaded = true;
  }
  final r = (await _native.invokeMapMethod<String, dynamic>('analyse', photo))!;
  return Analysis(
    path: r['path'] as String,
    score: r['score'] as double,
    redness: r['redness'] as double,
    skin: r['skin'] as double,
    light: r['light'] as double,
    sharp: r['sharp'] as double,
    box: (r['box'] as List?)?.cast<double>(),
  );
}

/// Copies a bundled sample to a file, so it goes through the same pipeline.
Future<String> sampleFile(String name) async {
  final data = await rootBundle.load('assets/samples/$name.jpg');
  final file = File('${Directory.systemTemp.path}/$name.jpg');
  await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  return file.path;
}
