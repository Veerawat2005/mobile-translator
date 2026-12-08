import numpy as np
import tensorflow as tf

MODEL_PATH = "actions3.h5"
OUT_PATH = "sign_model.tflite"

ACTIONS = ['สวัสดี', 'รอ', 'ขอบคุณ', 'กลับ', 'รัก', 'ตัด', 'หา', 'ขึ้น', 'ลง',
           'ยก', 'พา', 'ช่วย', 'เชื่อ', 'คุย', 'ฟัง', 'สูง', 'ยืม', 'เอา',
           'รู้จัก', 'บน', 'โกหก', 'กิน', 'กระโดด', 'รวม', 'วิ่ง', 'ไป', 'โง่',
           'พักผ่อน', 'ได้ยิน']

model = tf.keras.models.load_model(MODEL_PATH, compile=False)

# ล็อกอินพุตเป็น (1, 30, 258) เหมือนที่ใช้บนมือถือ
run = tf.function(lambda x: model(x, training=False))
concrete = run.get_concrete_function(tf.TensorSpec([1, 30, 258], tf.float32))


def convert(use_select_ops):
    conv = tf.lite.TFLiteConverter.from_concrete_functions([concrete], model)
    ops = [tf.lite.OpsSet.TFLITE_BUILTINS]
    if use_select_ops:
        ops.append(tf.lite.OpsSet.SELECT_TF_OPS)
    conv.target_spec.supported_ops = ops
    return conv.convert()


try:
    tflite_bytes = convert(use_select_ops=False)
    print("แปลงสำเร็จ: ใช้ builtin ops อย่างเดียว (ดีที่สุดสำหรับมือถือ)")
except Exception as e:
    print("builtin ops อย่างเดียวไม่ผ่าน:", str(e)[:300])
    tflite_bytes = convert(use_select_ops=True)
    print("แปลงสำเร็จ แต่ต้องใช้ SELECT_TF_OPS (ใช้บนมือถือยากกว่า)")

with open(OUT_PATH, "wb") as f:
    f.write(tflite_bytes)
with open("labels.txt", "w", encoding="utf-8") as f:
    f.write("\n".join(ACTIONS))
print(f"บันทึก {OUT_PATH} ({len(tflite_bytes) / 1e6:.2f} MB) และ labels.txt แล้ว")

# เทียบผล Keras กับ TFLite
interp = tf.lite.Interpreter(model_content=tflite_bytes)
interp.allocate_tensors()
inp = interp.get_input_details()[0]
out = interp.get_output_details()[0]
print("TFLite input:", inp["shape"], "output:", out["shape"])

rng = np.random.default_rng(0)
worst = 0.0
agree = 0
for _ in range(20):
    x = rng.random((1, 30, 258)).astype(np.float32)
    ref = model(x, training=False).numpy()[0]
    interp.set_tensor(inp["index"], x)
    interp.invoke()
    got = interp.get_tensor(out["index"])[0]
    worst = max(worst, float(np.max(np.abs(ref - got))))
    agree += int(np.argmax(ref) == np.argmax(got))
print(f"ต่างกันสูงสุด: {worst:.6f}  |  คำตอบตรงกัน {agree}/20")