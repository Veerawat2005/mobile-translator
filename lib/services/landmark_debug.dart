import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// ปุ่ม/ฟังก์ชันทดสอบชั่วคราว: ส่งรูป JPEG ไปให้ Android (MediaPipe) แล้วพิมพ์ผลออก log
class LandmarkDebug {
  static const _channel = MethodChannel('sign_landmarks');

  static Future<void> testExtract(Uint8List jpegBytes) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'extractFromJpeg',
        {'bytes': jpegBytes},
      );
      final vector = (result?['vector'] as List).cast<double>();
      final poseDetected = result?['poseDetected'];
      final handsDetected = result?['handsDetected'];
      final nonZero = vector.where((v) => v != 0).length;
      debugPrint('[LandmarkDebug] pose=$poseDetected hands=$handsDetected '
          'nonZeroValues=$nonZero/258');
      debugPrint('[LandmarkDebug] first10=${vector.take(10).toList()}');
    } catch (e) {
      debugPrint('[LandmarkDebug] FAILED: $e');
    }
  }
}