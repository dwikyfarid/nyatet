# google_mlkit_text_recognition merujuk pengenal skrip Cina/Devanagari/Jepang/
# Korea yang tidak kita bundel (Nyatet hanya butuh Latin). Tanpa aturan ini R8
# gagal di build rilis: "Missing class ...ChineseTextRecognizerOptions".
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# PP-OCR: libonnxruntime4j_jni.so mencari kelas dan konstruktor ini lewat
# namanya (JNI FindClass). ONNX Runtime tidak membawa aturan R8 sendiri; bila
# namanya diubah, app mati di kode native saat membaca nota dan try/catch tidak
# bisa menangkapnya. Dijaga oleh tooling/cek_kelas_jni.py.
-keep class ai.onnxruntime.** { *; }
# Sama untuk OpenCV: kelas exception yang dilempar dari libopencv_java4.so.
-keep class org.opencv.core.CvException { *; }
