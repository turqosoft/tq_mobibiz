import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:onnxruntime/onnxruntime.dart';

class AntiSpoofService {
  AntiSpoofService._();
  static final AntiSpoofService instance = AntiSpoofService._();

  static const _modelPaths = [
    'assets/models/minifasnet_v2.onnx',
    'assets/models/minifasnet_v1se.onnx',
  ];
  static const _scales = [2.7, 4.0];

  final List<OrtSession> _sessions = [];
  FaceDetector? _detector;
  Future<void>? _initFuture;

  /// Safe to call many times; loads the models once.
  Future<void> init() => _initFuture ??= _init().catchError((Object e) {
    _initFuture = null; // allow a retry next time
    throw e;
  });

  Future<void> _init() async {
    OrtEnv.instance.init();
    final options = OrtSessionOptions();
    for (final path in _modelPaths) {
      final raw = await rootBundle.load(path);
      _sessions.add(OrtSession.fromBuffer(raw.buffer.asUint8List(), options));
    }
    _detector = FaceDetector(
      options: FaceDetectorOptions(performanceMode: FaceDetectorMode.accurate),
    );
  }

  /// Probability (0..1) that the photo shows a real, live face.
  /// Returns null if exactly one face was not found.
  Future<double?> realScore(String imagePath) async {
    await init();

    final faces =
    await _detector!.processImage(InputImage.fromFilePath(imagePath));
    if (faces.length != 1) return null;
    final box = faces.first.boundingBox;

    final bytes = await File(imagePath).readAsBytes();
    final scales = _scales;

    // Decoding and cropping a full-size JPEG is heavy, so keep it off the UI thread
    final inputs = await Isolate.run(() => _prepareInputs(
      bytes,
      box.left,
      box.top,
      box.width,
      box.height,
      scales,
    ));
    if (inputs == null) return null;

    double sum = 0;
    for (var i = 0; i < _sessions.length; i++) {
      sum += _realProbability(_sessions[i], inputs[i]);
    }
    return sum / _sessions.length;
  }

  double _realProbability(OrtSession session, Float32List data) {
    final input = OrtValueTensor.createTensorWithDataList(data, [1, 3, 80, 80]);
    final runOptions = OrtRunOptions();
    List<OrtValue?>? outputs;
    try {
      outputs = session.run(runOptions, {'input': input});
      final raw = outputs[0]!.value as List;
      final logits =
      (raw.first as List).map((e) => (e as num).toDouble()).toList();

      // softmax; class index 1 = real face
      final maxLogit = logits.reduce(math.max);
      final exps = logits.map((l) => math.exp(l - maxLogit)).toList();
      final total = exps.reduce((a, b) => a + b);
      return exps[1] / total;
    } finally {
      input.release();
      runOptions.release();
      outputs?.forEach((o) => o?.release());
    }
  }
}

/// Top-level so it can run in an isolate.
/// Crops around the face at each scale, resizes to 80x80 and returns
/// BGR float32 data (raw 0-255 values) in NCHW order.
List<Float32List>? _prepareInputs(
    Uint8List bytes,
    double left,
    double top,
    double boxW,
    double boxH,
    List<double> scales,
    ) {
  var image = img.decodeImage(bytes);
  if (image == null) return null;
  image = img.bakeOrientation(image); // make the pixels upright

  final w = image.width;
  final h = image.height;
  final result = <Float32List>[];

  for (final s in scales) {
    final scale = math.min(math.min((h - 1) / boxH, (w - 1) / boxW), s);
    final newW = boxW * scale;
    final newH = boxH * scale;
    final cx = left + boxW / 2;
    final cy = top + boxH / 2;

    final x1 = math.max(0.0, cx - newW / 2);
    final y1 = math.max(0.0, cy - newH / 2);
    final x2 = math.min(w - 1.0, cx + newW / 2);
    final y2 = math.min(h - 1.0, cy + newH / 2);

    final cropW = (x2 - x1).round();
    final cropH = (y2 - y1).round();
    if (cropW <= 0 || cropH <= 0) return null;

    final crop = img.copyCrop(
      image,
      x: x1.round(),
      y: y1.round(),
      width: cropW,
      height: cropH,
    );
    final resized = img.copyResize(
      crop,
      width: 80,
      height: 80,
      interpolation: img.Interpolation.linear,
    );

    const plane = 80 * 80;
    final data = Float32List(3 * plane);
    for (var y = 0; y < 80; y++) {
      for (var x = 0; x < 80; x++) {
        final p = resized.getPixel(x, y);
        final i = y * 80 + x;
        data[i] = p.b.toDouble(); // B plane
        data[plane + i] = p.g.toDouble(); // G plane
        data[2 * plane + i] = p.r.toDouble(); // R plane
      }
    }
    result.add(data);
  }
  return result;
}