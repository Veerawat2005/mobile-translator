import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

/// โหลดโมเดลแปลภาษามือ (LSTM 30 เฟรม x 258 ค่า) และทำนายคำ
class SignClassifier {
  static const int seqLen = 30;
  static const int featureLen = 258; // pose 132 + มือซ้าย 63 + มือขวา 63

  late final Interpreter _interpreter;
  late final List<String> labels;

  static Future<SignClassifier> load() async {
    final c = SignClassifier();
    // ถ้า error ว่าหา asset ไม่เจอ ลองเปลี่ยนเป็น 'sign_model.tflite'
    c._interpreter = await Interpreter.fromAsset('assets/sign_model.tflite');
    final raw = await rootBundle.loadString('assets/labels.txt');
    c.labels = raw.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return c;
  }

  /// window ต้องมี 30 เฟรม เฟรมละ 258 ค่า
  ({String label, double confidence}) predict(List<List<double>> window) {
    assert(window.length == seqLen && window.first.length == featureLen);
    final input = [window];
    final output = List.generate(1, (_) => List.filled(labels.length, 0.0));
    _interpreter.run(input, output);

    final probs = output[0];
    var best = 0;
    for (var i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) best = i;
    }
    return (label: labels[best], confidence: probs[best]);
  }

  /// ทดสอบว่าโหลดและรันโมเดลได้ (ใช้ข้อมูลศูนย์ ผลไม่มีความหมาย)
  static Future<void> selfTest() async {
    try {
      final c = await load();
      debugPrint('[SignClassifier] labels: ${c.labels.length}');
      debugPrint('[SignClassifier] input: ${c._interpreter.getInputTensor(0).shape}, '
          'output: ${c._interpreter.getOutputTensor(0).shape}');
      final zeros = List.generate(seqLen, (_) => List.filled(featureLen, 0.0));
      final r = c.predict(zeros);
      debugPrint('[SignClassifier] OK -> ${r.label} (${r.confidence.toStringAsFixed(2)})');
    } catch (e) {
      debugPrint('[SignClassifier] FAILED: $e');
    }
  }
}