# มือคุย (Thai Sign Translator)

แอป Android สำหรับแปลภาษามือไทยเป็นข้อความแบบเรียลไทม์ พัฒนาด้วย Flutter
ใช้ MediaPipe ดึงจุดท่าทางร่างกายและมือจากกล้อง แล้วส่งให้โมเดล LSTM (TensorFlow Lite) ทำนายคำ

> **สถานะ: ต้นแบบ (prototype)** ยังไม่พร้อมใช้งานจริง ดูหัวข้อ [สถานะและข้อจำกัด](#สถานะและข้อจำกัด)

*English summary: a Flutter + MediaPipe + TFLite prototype that translates Thai sign language (29 isolated words) from the camera to text. Android only (arm64 device required). UI and model inference work; the real-time camera pipeline is still being debugged.*

📱 Application Screenshot

หน้าหลัก (Home Screen)
![Uploading cf018f55-378f-42ca-bd90-e8e3e9bb6b79.jpg…]()



🎬 Demo Video

[▶️ คลิกเพื่อรับชมวิดีโอสาธิตการใช้งาน (Demo Video)](ใส่ลิงก์วิดีโอ GitHub ที่นี่)

## ฟีเจอร์

- UI 5 หน้า: Splash, Home, Translate, History, Settings
- หน้า Translate แสดงกล้องจริง พร้อมกรอบวางมือและแถบข้อความที่แปลได้
- โหลดและรันโมเดลภาษามือ (TFLite) บนเครื่อง ไม่ต้องใช้อินเทอร์เน็ต
- ดึง landmark ท่าทาง + มือด้วย MediaPipe Tasks ฝั่ง Android (Kotlin) ส่งให้ Flutter ผ่าน MethodChannel
- รองรับคำศัพท์ 29 คำ (ดูด้านล่าง)

## ภาพรวมการทำงาน

```
กล้อง (Flutter camera)
   -> เฟรม YUV420
   -> Kotlin: แปลงเป็นภาพ + หมุน/กลับด้านภาพ
   -> MediaPipe Pose Landmarker + Hand Landmarker
   -> เวคเตอร์ 258 ค่า/เฟรม  (pose 33x4 + มือซ้าย 21x3 + มือขวา 21x3)
   -> เก็บ 30 เฟรมล่าสุด
   -> TFLite (LSTM)  ->  คำ + ความมั่นใจ
   -> แสดงผลบนหน้า Translate
```

กฎการยอมรับคำ: ความมั่นใจ > 0.8 และผลทำนายเหมือนกัน 10 ครั้งติดกัน แล้วเก็บ 5 คำล่าสุดเป็นประโยค

## คำศัพท์ที่รองรับ (29 คำ)

สวัสดี, รอ, ขอบคุณ, กลับ, รัก, ตัด, หา, ขึ้น, ลง, ยก, พา, ช่วย, เชื่อ, คุย, ฟัง, สูง, ยืม, เอา, รู้จัก, บน, โกหก, กิน, กระโดด, รวม, วิ่ง, ไป, โง่, พักผ่อน, ได้ยิน

เป็น "คำเดี่ยว" ไม่ใช่การแปลประโยคต่อเนื่อง ภาษามือไทยมีไวยากรณ์ของตัวเอง ไม่ใช่ภาษาไทยเรียงคำต่อคำ

## โครงสร้างโปรเจกต์

```
lib/
  main.dart
  screens/        splash, home, translate, history, settings
  services/       sign_classifier.dart (โหลด/รัน TFLite)
                  landmark_stream.dart (ส่งเฟรมไป Kotlin)
  theme/, widgets/
assets/
  sign_model.tflite   โมเดล (แปลงจาก actions3.h5)
  labels.txt          ป้ายคำ 29 คำ
android/app/src/main/
  kotlin/.../MainActivity.kt        MethodChannel + เธรดพื้นหลัง
  kotlin/.../LandmarkExtractor.kt   MediaPipe Pose/Hand -> เวคเตอร์ 258 ค่า
  assets/hand_landmarker.task, pose_landmarker_full.task
model/
  Mediapipe_ThaiHandSign-main/      สคริปต์ Python ที่ใช้ทดลองและแปลงโมเดล
```

## ข้อกำหนดเบื้องต้น

- Flutter SDK (Dart ตาม `pubspec.yaml`) และ Android Studio
- **โทรศัพท์ Android จริงแบบ ARM (arm64)** เปิด USB debugging แล้ว
  - รันบน emulator x86_64 **ไม่ได้** เพราะ MediaPipe Tasks ไม่มีไลบรารีเนทีฟของ x86_64 (จะ crash ด้วย `libmediapipe_tasks_vision_jni.so not found`)
  - Android 7.0 (API 24) ขึ้นไป
- Windows: เปิด Developer Mode (Flutter ต้องใช้ symlink สำหรับปลั๊กอิน)

## วิธีรัน

```powershell
git clone https://github.com/Veerawat2005/mobile-translator.git
cd mobile-translator
flutter pub get
flutter devices
flutter run -d <รหัสอุปกรณ์>
```

ครั้งแรกที่เข้าหน้าแปลภาษามือ ให้อนุญาตสิทธิ์กล้อง

### ไฟล์โมเดล MediaPipe (`.task`)

ถ้าไฟล์ใน `android/app/src/main/assets/` ไม่อยู่ใน repo ให้ดาวน์โหลดไว้ที่นั่น:

```powershell
Invoke-WebRequest -Uri "https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task" -OutFile "android\app\src\main\assets\hand_landmarker.task"
Invoke-WebRequest -Uri "https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_full/float16/1/pose_landmarker_full.task" -OutFile "android\app\src\main\assets\pose_landmarker_full.task"
```

### ค่าตั้งต้น Gradle ที่จำเป็น (บนเครื่องที่โปรเจกต์กับ pub cache อยู่คนละไดรฟ์)

ใน `android/gradle.properties`:

```
kotlin.jvm.target.validation.mode=warning
kotlin.incremental=false
```

## แปลงโมเดลเป็น TFLite (ถ้าต้องการทำซ้ำ)

สคริปต์อยู่ในโฟลเดอร์ `model/` ใช้ Python 3.11 กับ `tensorflow==2.15.0`, `mediapipe==0.10.14`, `numpy<2`

- `convert_tflite.py` แปลง `actions3.h5` เป็น `sign_model.tflite` (อินพุต `[1, 30, 258]` เอาต์พุต `[1, 29]`)
- `test_webcam.py` ทดสอบโมเดลกับเว็บแคมบนคอมพิวเตอร์

## สถานะและข้อจำกัด

ทำได้แล้ว:
- UI ครบ 5 หน้า
- โมเดล TFLite โหลดและรันบนเครื่องจริงได้
- MediaPipe ดึง pose และมือจาก **รูปนิ่ง** ได้ถูกต้อง (ได้เวคเตอร์ 258 ค่า)
- ย้ายงานประมวลผลไปเธรดพื้นหลัง ลดอาการแลคของกล้อง

ยังทำไม่เสร็จ / ปัญหาที่ทราบ:
- **สตรีมวิดีโอเรียลไทม์ยังตรวจจับคนไม่เจอ** (`pose=false`) เชื่อว่าเกี่ยวกับมุมหมุนภาพของสตรีมกล้อง กำลังแก้
- ยังไม่ได้เทียบค่า landmark ของ MediaPipe บนมือถือกับของ Python (Holistic) ตอนเทรน ความแม่นยำจึงอาจต่ำกว่าที่คาด
- ยังไม่ได้วัดความแม่นยำเชิงปริมาณ
- โมเดลไม่มีคลาส "ไม่ได้ทำท่า" จึงเดาคำใดคำหนึ่งเสมอ ตอนนี้กันด้วยเงื่อนไข "ต้องเห็นมือ"
- ข้อมูลเทรนต้นทางมาจากคนเดียวและกล้องตัวเดียว ความแม่นยำกับคนอื่นอาจต่ำ
- หน้า History และ Settings ยังเป็นข้อมูลจำลอง ไม่บันทึกจริง ปุ่มคัดลอก/อ่านออกเสียง/ความไวยังไม่ทำงาน
- ทดสอบบนเครื่องเดียว (Samsung Galaxy Note10 Lite, Android 13) ยังไม่ทดสอบ iOS

## แผนพัฒนาต่อ

- แก้มุมหมุนภาพของสตรีมและเทียบ landmark กับ Python
- เก็บชุดข้อมูลเพิ่มจากหลายคน และเทรนโมเดลใหม่ (เพิ่มคลาส "ไม่ได้ทำท่า")
- อ่านออกเสียง (TTS) และบันทึกประวัติ/การตั้งค่าจริง
- เรียงคำเป็นประโยคตามไวยากรณ์ภาษามือไทย

## เครดิตและไลเซนส์

- โมเดลและแนวคิดการดึง keypoint มาจากโปรเจกต์
  [Mediapipe_ThaiHandSign](https://github.com/AruchaK/Mediapipe_ThaiHandSign) โดย AruchaK (ไลเซนส์ MIT)
  ข้อมูลเทรนเป็นของผู้เขียนต้นทาง
- [MediaPipe](https://ai.google.dev/edge/mediapipe) (Google), [TensorFlow Lite](https://www.tensorflow.org/lite), [Flutter](https://flutter.dev)
- แพ็กเกจหลัก: `camera`, `tflite_flutter`, `google_fonts`
- ตัวอย่างท่ามือภาษามือไทยอ้างอิงจาก [th-sl.com](https://www.th-sl.com/)

