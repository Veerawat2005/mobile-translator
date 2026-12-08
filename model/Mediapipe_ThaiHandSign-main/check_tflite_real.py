import cv2
import numpy as np
import mediapipe as mp
import tensorflow as tf

ACTIONS = open("labels.txt", encoding="utf-8").read().split("\n")
keras_model = tf.keras.models.load_model("actions3.h5", compile=False)

interp = tf.lite.Interpreter(model_path="sign_model.tflite")
interp.allocate_tensors()
inp = interp.get_input_details()[0]
out = interp.get_output_details()[0]

mp_holistic = mp.solutions.holistic


def extract_keypoints(r):
    pose = (np.array([[l.x, l.y, l.z, l.visibility]
                      for l in r.pose_landmarks.landmark]).flatten()
            if r.pose_landmarks else np.zeros(33 * 4))
    lh = (np.array([[l.x, l.y, l.z]
                    for l in r.left_hand_landmarks.landmark]).flatten()
          if r.left_hand_landmarks else np.zeros(21 * 3))
    rh = (np.array([[l.x, l.y, l.z]
                    for l in r.right_hand_landmarks.landmark]).flatten()
          if r.right_hand_landmarks else np.zeros(21 * 3))
    return np.concatenate([pose, lh, rh])


cap = cv2.VideoCapture(0)
seq, worst, agree, total = [], 0.0, 0, 0
counts = {}

with mp_holistic.Holistic(min_detection_confidence=0.5,
                          min_tracking_confidence=0.5) as holistic:
    while cap.isOpened():
        ok, frame = cap.read()
        if not ok:
            break
        frame = cv2.flip(frame, 1)
        res = holistic.process(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
        seq.append(extract_keypoints(res))
        seq = seq[-30:]

        hands = bool(res.left_hand_landmarks or res.right_hand_landmarks)
        if len(seq) == 30 and hands:
            x = np.expand_dims(np.array(seq, dtype=np.float32), axis=0)
            a = keras_model(x, training=False).numpy()[0]
            interp.set_tensor(inp["index"], x)
            interp.invoke()
            b = interp.get_tensor(out["index"])[0]
            worst = max(worst, float(np.max(np.abs(a - b))))
            agree += int(np.argmax(a) == np.argmax(b))
            total += 1
            w = ACTIONS[int(np.argmax(a))]
            counts[w] = counts.get(w, 0) + 1

        cv2.putText(frame, f"samples: {total}  (q = stop)", (10, 30),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.8, (0, 255, 0), 2)
        cv2.imshow("check tflite", frame)
        if cv2.waitKey(10) & 0xFF == ord("q"):
            break

cap.release()
cv2.destroyAllWindows()
print(f"\nเฟรมที่เทียบ: {total}")
print(f"ต่างกันสูงสุด: {worst:.6f}")
print(f"คำตอบตรงกัน: {agree}/{total}")
print("คำที่ทำนายบ่อย:", sorted(counts.items(), key=lambda kv: -kv[1])[:8])