package com.example.translator

import android.content.Context
import android.graphics.Bitmap
import android.util.Log
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.core.Delegate
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker

/** ผลลัพธ์การดึง landmark 1 เฟรม: เวคเตอร์ 258 ค่า + จำนวนมือ/ท่าทางที่ตรวจเจอ (เอาไว้ debug) */
data class LandmarkFrame(
    val vector: FloatArray,
    val poseDetected: Boolean,
    val handsDetected: Int,
)

/**
 * ต้องสร้างและเรียกใช้จากเธรดเดียวกันเสมอ (GPU delegate ผูกกับเธรดที่สร้าง)
 * ใน MainActivity ทำแบบนี้อยู่แล้วเพราะใช้ worker เธรดเดียว
 */
class LandmarkExtractor(context: Context) {
    private val poseLandmarker: PoseLandmarker
    private val handLandmarker: HandLandmarker

    // โหมด VIDEO ต้องการ timestamp (มิลลิวินาที) ที่เพิ่มขึ้นเรื่อย ๆ เท่านั้น
    private var lastTimestampMs = 0L

    // เวลาที่ใช้ล่าสุด (มิลลิวินาที) เอาไว้ debug ความเร็ว
    var lastPoseMs = 0L
    var lastHandMs = 0L

    init {
        // ลอง GPU ก่อน ถ้าเครื่องไม่รองรับหรือสร้างไม่สำเร็จ ให้ถอยกลับไปใช้ CPU
        poseLandmarker = try {
            buildPose(context, Delegate.GPU).also { Log.i(TAG, "pose delegate = GPU") }
        } catch (e: Throwable) {
            Log.w(TAG, "pose GPU failed, fallback to CPU: $e")
            buildPose(context, Delegate.CPU).also { Log.i(TAG, "pose delegate = CPU") }
        }

        handLandmarker = try {
            buildHand(context, Delegate.GPU).also { Log.i(TAG, "hand delegate = GPU") }
        } catch (e: Throwable) {
            Log.w(TAG, "hand GPU failed, fallback to CPU: $e")
            buildHand(context, Delegate.CPU).also { Log.i(TAG, "hand delegate = CPU") }
        }
    }

    private fun buildPose(context: Context, delegate: Delegate): PoseLandmarker {
        val options = PoseLandmarker.PoseLandmarkerOptions.builder()
            .setBaseOptions(
                BaseOptions.builder()
                    .setModelAssetPath("pose_landmarker_full.task")
                    .setDelegate(delegate)
                    .build()
            )
            // VIDEO: ตรวจจับครั้งแรกแล้วติดตามต่อเนื่อง ไม่ต้องหาตัวคนใหม่ทุกเฟรม
            .setRunningMode(RunningMode.VIDEO)
            .setNumPoses(1)
            .setMinPoseDetectionConfidence(0.3f)
            .setMinPosePresenceConfidence(0.3f)
            .setMinTrackingConfidence(0.3f)
            .build()
        return PoseLandmarker.createFromOptions(context, options)
    }

    private fun buildHand(context: Context, delegate: Delegate): HandLandmarker {
        val options = HandLandmarker.HandLandmarkerOptions.builder()
            .setBaseOptions(
                BaseOptions.builder()
                    .setModelAssetPath("hand_landmarker.task")
                    .setDelegate(delegate)
                    .build()
            )
            .setRunningMode(RunningMode.VIDEO)
            .setNumHands(2)
            .setMinHandDetectionConfidence(0.3f)
            .setMinHandPresenceConfidence(0.3f)
            .setMinTrackingConfidence(0.3f)
            .build()
        return HandLandmarker.createFromOptions(context, options)
    }

    private fun nextTimestampMs(): Long {
        val now = System.nanoTime() / 1_000_000L
        lastTimestampMs = if (now > lastTimestampMs) now else lastTimestampMs + 1
        return lastTimestampMs
    }

    /** pose 33*4 (132) + มือซ้าย 21*3 (63) + มือขวา 21*3 (63) = 258 */
    fun extract(bitmap: Bitmap): LandmarkFrame {
        val mpImage = BitmapImageBuilder(bitmap).build()
        val out = FloatArray(258)
        val ts = nextTimestampMs()

        val tPose = System.nanoTime()
        val poseResult = poseLandmarker.detectForVideo(mpImage, ts)
        lastPoseMs = (System.nanoTime() - tPose) / 1_000_000
        var poseFound = false
        if (poseResult.landmarks().isNotEmpty()) {
            poseFound = true
            val lm = poseResult.landmarks()[0]
            for (i in 0 until 33) {
                val p = lm[i]
                out[i * 4 + 0] = p.x()
                out[i * 4 + 1] = p.y()
                out[i * 4 + 2] = p.z()
                out[i * 4 + 3] = if (p.visibility().isPresent) p.visibility().get() else 0f
            }
        }

        val tHand = System.nanoTime()
        val handResult = handLandmarker.detectForVideo(mpImage, ts)
        lastHandMs = (System.nanoTime() - tHand) / 1_000_000
        val leftBase = 132
        val rightBase = 132 + 63
        for (h in handResult.landmarks().indices) {
            val handLms = handResult.landmarks()[h]
            // handedness: "Left"/"Right" จากมุมมองกล้อง (ยังไม่ยืนยันว่าตรงกับตอนเทรนโมเดล ต้องเทียบกับ Python)
            val handedness = handResult.handednesses()[h][0].categoryName()
            val base = if (handedness == "Left") leftBase else rightBase
            for (i in 0 until 21) {
                val p = handLms[i]
                out[base + i * 3 + 0] = p.x()
                out[base + i * 3 + 1] = p.y()
                out[base + i * 3 + 2] = p.z()
            }
        }

        return LandmarkFrame(out, poseFound, handResult.landmarks().size)
    }

    fun close() {
        poseLandmarker.close()
        handLandmarker.close()
    }

    private companion object {
        const val TAG = "SignLandmarks"
    }
}