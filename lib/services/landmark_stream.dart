import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FrameResult {
  final List<double> vector;
  final bool poseDetected;
  final int handsDetected;
  FrameResult(this.vector, this.poseDetected, this.handsDetected);
}

/// ส่งเฟรมวิดีโอ (YUV) ไปให้ Android (MediaPipe) แล้วรับเวคเตอร์ 258 ค่ากลับมา
class LandmarkStream {
  static const _channel = MethodChannel('sign_landmarks');

  static Future<FrameResult?> extract(
      CameraImage image, {
        required int rotationDegrees,
        required bool mirror,
      }) async {
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'extractFromYuv',
        {
          'y': yPlane.bytes,
          'u': uPlane.bytes,
          'v': vPlane.bytes,
          'yRowStride': yPlane.bytesPerRow,
          'uvRowStride': uPlane.bytesPerRow,
          'uvPixelStride': uPlane.bytesPerPixel ?? 1,
          'width': image.width,
          'height': image.height,
          'rotationDegrees': rotationDegrees,
          'mirror': mirror,
        },
      );
      if (result == null) {
        debugPrint('[LandmarkStream] native returned null');
        return null;
      }
      return FrameResult(
        (result['vector'] as List).cast<double>(),
        result['poseDetected'] as bool,
        result['handsDetected'] as int,
      );
    } on PlatformException catch (e) {
      debugPrint('[LandmarkStream] PlatformException: ${e.code} / ${e.message}');
      return null;
    } catch (e, st) {
      debugPrint('[LandmarkStream] error: $e\n$st');
      return null;
    }
  }
}