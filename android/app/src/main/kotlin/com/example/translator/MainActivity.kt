package com.example.translator

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.Rect
import android.graphics.YuvImage
import android.media.ExifInterface
import android.util.Log
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val CHANNEL = "sign_landmarks"
    private var extractor: LandmarkExtractor? = null

    // งานหนักทั้งหมดทำบนเธรดเดียวนี้ ไม่แตะ main thread
    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "extractFromJpeg" -> handleJpeg(call, result)
                    "extractFromYuv" -> handleYuv(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun frameToMap(frame: LandmarkFrame): Map<String, Any> = mapOf(
        "vector" to frame.vector.toList(),
        "poseDetected" to frame.poseDetected,
        "handsDetected" to frame.handsDetected,
    )

    // เรียกจากเธรด worker เท่านั้น จึงไม่มีปัญหา race
    private fun getExtractor(): LandmarkExtractor {
        if (extractor == null) extractor = LandmarkExtractor(applicationContext)
        return extractor!!
    }

    private fun handleJpeg(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")
        if (bytes == null) {
            result.error("EXTRACT_FAILED", "no bytes", null)
            return
        }
        worker.execute {
            try {
                val bitmap = decodeAndRotateJpeg(bytes)
                    ?: throw IllegalArgumentException("decode bitmap failed")
                val map = frameToMap(getExtractor().extract(bitmap))
                mainHandler.post { result.success(map) }
            } catch (e: Exception) {
                Log.e("SignLandmarks", "extract failed", e)
                mainHandler.post { result.error("EXTRACT_FAILED", e.toString(), null) }
            }
        }
    }

    private fun handleYuv(call: MethodCall, result: MethodChannel.Result) {
        // อ่านพารามิเตอร์ให้เสร็จก่อน แล้วโยนงานหนักไปเธรดพื้นหลัง
        val yBytes = call.argument<ByteArray>("y")
        val uBytes = call.argument<ByteArray>("u")
        val vBytes = call.argument<ByteArray>("v")
        val yRowStride = call.argument<Int>("yRowStride")
        val uvRowStride = call.argument<Int>("uvRowStride")
        val uvPixelStride = call.argument<Int>("uvPixelStride")
        val width = call.argument<Int>("width")
        val height = call.argument<Int>("height")
        val rotationDegrees = call.argument<Int>("rotationDegrees") ?: 0
        val mirror = call.argument<Boolean>("mirror") ?: false

        if (yBytes == null || uBytes == null || vBytes == null ||
            yRowStride == null || uvRowStride == null || uvPixelStride == null ||
            width == null || height == null
        ) {
            result.error("EXTRACT_FAILED", "missing arguments", null)
            return
        }

        worker.execute {
            try {
                val tStart = System.nanoTime()
                val nv21 = yuv420ToNv21(
                    yBytes, uBytes, vBytes, width, height,
                    yRowStride, uvRowStride, uvPixelStride
                )
                val yuvImage = YuvImage(nv21, ImageFormat.NV21, width, height, null)
                val out = ByteArrayOutputStream()
                yuvImage.compressToJpeg(Rect(0, 0, width, height), 80, out)
                val jpegBytes = out.toByteArray()
                var bitmap = BitmapFactory.decodeByteArray(jpegBytes, 0, jpegBytes.size)
                    ?: throw IllegalArgumentException("decode failed")

                val matrix = Matrix()
                if (rotationDegrees != 0) matrix.postRotate(rotationDegrees.toFloat())
                if (mirror) matrix.postScale(-1f, 1f)
                if (!matrix.isIdentity) {
                    bitmap = Bitmap.createBitmap(
                        bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true
                    )
                }

                val tPrep = System.nanoTime()
                val ex = getExtractor()
                val map = frameToMap(ex.extract(bitmap))
                logTiming((tPrep - tStart) / 1_000_000, ex.lastPoseMs, ex.lastHandMs)
                mainHandler.post { result.success(map) }
            } catch (e: Exception) {
                Log.e("SignLandmarks", "extract failed", e)
                mainHandler.post { result.error("EXTRACT_FAILED", e.toString(), null) }
            }
        }
    }

    // --- debug: เฉลี่ยเวลาต่อเฟรมทุก 15 เฟรม (เรียกจากเธรด worker เท่านั้น) ---
    private var timingCount = 0
    private var prepSum = 0L
    private var poseSum = 0L
    private var handSum = 0L

    private fun logTiming(prepMs: Long, poseMs: Long, handMs: Long) {
        prepSum += prepMs; poseSum += poseMs; handSum += handMs
        timingCount++
        if (timingCount % 15 == 0) {
            Log.d("SignLandmarks", "avg/15 frames: prep(yuv->bitmap)=${prepSum / 15}ms pose=${poseSum / 15}ms hand=${handSum / 15}ms")
            prepSum = 0; poseSum = 0; handSum = 0
        }
    }

    /** อ่าน EXIF orientation จาก JPEG แล้วหมุนภาพให้ตั้งตรง (ใช้กับรูปถ่ายนิ่ง) */
    private fun decodeAndRotateJpeg(bytes: ByteArray): Bitmap? {
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
        val exif = ExifInterface(ByteArrayInputStream(bytes))
        val orientation = exif.getAttributeInt(
            ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL
        )
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            else -> return bitmap
        }
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    }

    /** รวม Y, U, V (YUV_420_888) เป็น NV21 */
    private fun yuv420ToNv21(
        yBytes: ByteArray, uBytes: ByteArray, vBytes: ByteArray,
        width: Int, height: Int,
        yRowStride: Int, uvRowStride: Int, uvPixelStride: Int
    ): ByteArray {
        val nv21 = ByteArray(width * height * 3 / 2)
        var pos = 0
        for (row in 0 until height) {
            System.arraycopy(yBytes, row * yRowStride, nv21, pos, width)
            pos += width
        }
        val uvHeight = height / 2
        val uvWidth = width / 2
        for (row in 0 until uvHeight) {
            val rowStart = row * uvRowStride
            for (col in 0 until uvWidth) {
                val idx = rowStart + col * uvPixelStride
                nv21[pos++] = vBytes[idx]
                nv21[pos++] = uBytes[idx]
            }
        }
        return nv21
    }

    override fun onDestroy() {
        worker.execute { extractor?.close() }
        worker.shutdown()
        super.onDestroy()
    }
}