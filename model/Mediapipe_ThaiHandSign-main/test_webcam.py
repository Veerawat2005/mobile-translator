import cv2
import numpy as np
import mediapipe as mp
import tensorflow as tf
from PIL import ImageFont, Image, ImageDraw

MODEL_PATH = "actions3.h5"
THRESHOLD = 0.8
FLIP = True  # repo เดิมพลิกภาพแนวนอนตอนรัน ถ้าผลเพี้ยนลองเปลี่ยนเป็น False

# ลำดับต้องตรงกับ "Normal model" ใน actions.txt (29 คำ)
ACTIONS = ['สวัสดี', 'รอ', 'ขอบคุณ', 'กลับ', 'รัก', 'ตัด', 'หา', 'ขึ้น', 'ลง',
           'ยก', 'พา', 'ช่วย', 'เชื่อ', 'คุย', 'ฟัง', 'สูง', 'ยืม', 'เอา',
           'รู้จัก', 'บน', 'โกหก', 'กิน', 'กระโดด', 'รวม', 'วิ่ง', 'ไป', 'โง่',
           'พักผ่อน', 'ได้ยิน']

model = tf.keras.models.load_model(MODEL_PATH, compile=False)
print("input:", model.input_shape, "output:", model.output_shape)
assert model.input_shape[-1] == 258, "โมเดลนี้ไม่ใช่รุ่น 258 ค่า"
assert model.output_shape[-1] == len(ACTIONS), "จำนวนคำไม่ตรงกับ ACTIONS"

mp_holistic = mp.solutions.holistic
mp_draw = mp.solutions.drawing_utils
font = ImageFont.truetype("angsana.ttc", 40)

# วาดเฉพาะไหล่ แขน มือ และลำตัว (ไม่วาดจุดใบหน้า)
BODY_IDX = set(range(11, 25))
BODY_CONN = [c for c in mp_holistic.POSE_CONNECTIONS
             if c[0] in BODY_IDX and c[1] in BODY_IDX]


def draw_pose_body(frame, pose_landmarks):
    if not pose_landmarks:
        return
    h, w = frame.shape[:2]
    lm = pose_landmarks.landmark
    for a, b in BODY_CONN:
        cv2.line(frame, (int(lm[a].x * w), int(lm[a].y * h)),
                 (int(lm[b].x * w), int(lm[b].y * h)), (121, 44, 80), 2)
    for i in BODY_IDX:
        cv2.circle(frame, (int(lm[i].x * w), int(lm[i].y * h)), 4, (10, 22, 80), -1)


def extract_keypoints(r):
    # ป้อนเข้าโมเดลครบเหมือนตอนเทรน: pose 33 จุด (รวมจุดใบหน้า 11 จุดแรก) + มือซ้าย + มือขวา
    pose = (np.array([[l.x, l.y, l.z, l.visibility]
                      for l in r.pose_landmarks.landmark]).flatten()
            if r.pose_landmarks else np.zeros(33 * 4))
    lh = (np.array([[l.x, l.y, l.z]
                    for l in r.left_hand_landmarks.landmark]).flatten()
          if r.left_hand_landmarks else np.zeros(21 * 3))
    rh = (np.array([[l.x, l.y, l.z]
                    for l in r.right_hand_landmarks.landmark]).flatten()
          if r.right_hand_landmarks else np.zeros(21 * 3))
    return np.concatenate([pose, lh, rh])  # 132 + 63 + 63 = 258


def put_thai(img, text, xy, color=(255, 255, 255)):
    pil = Image.fromarray(img)
    ImageDraw.Draw(pil).text(xy, text, font=font, fill=color)
    return np.array(pil)


cap = cv2.VideoCapture(0)
sequence, preds, sentence = [], [], []

with mp_holistic.Holistic(min_detection_confidence=0.5,
                          min_tracking_confidence=0.5) as holistic:
    while cap.isOpened():
        ok, frame = cap.read()
        if not ok:
            break
        if FLIP:
            frame = cv2.flip(frame, 1)

        rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
        results = holistic.process(rgb)

        draw_pose_body(frame, results.pose_landmarks)
        mp_draw.draw_landmarks(frame, results.left_hand_landmarks, mp_holistic.HAND_CONNECTIONS)
        mp_draw.draw_landmarks(frame, results.right_hand_landmarks, mp_holistic.HAND_CONNECTIONS)

        sequence.append(extract_keypoints(results))
        sequence = sequence[-30:]

        guess = ""
        if len(sequence) == 30:
            x = np.expand_dims(np.array(sequence, dtype=np.float32), axis=0)
            res = model(x, training=False).numpy()[0]
            best = int(np.argmax(res))
            preds.append(best)
            guess = f"{ACTIONS[best]} ({res[best]:.2f})"

            # ใช้ผลเมื่อ 10 ครั้งล่าสุดตรงกัน และมั่นใจเกิน THRESHOLD
            if (len(preds) >= 10 and len(set(preds[-10:])) == 1
                    and res[best] > THRESHOLD):
                word = ACTIONS[best]
                if not sentence or sentence[-1] != word:
                    sentence.append(word)
                sentence = sentence[-5:]

        cv2.rectangle(frame, (0, 0), (frame.shape[1], 90), (60, 40, 30), -1)
        frame = put_thai(frame, "ประโยค: " + " ".join(sentence), (10, 0))
        frame = put_thai(frame, "เดา: " + guess, (10, 45), (120, 255, 120))

        cv2.imshow("Thai sign test (q = ออก, c = ล้าง)", frame)
        key = cv2.waitKey(10) & 0xFF
        if key == ord("q"):
            break
        if key == ord("c"):
            sentence.clear()

cap.release()
cv2.destroyAllWindows()