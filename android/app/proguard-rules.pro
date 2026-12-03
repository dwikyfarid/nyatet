# google_mlkit_text_recognition merujuk pengenal skrip Cina/Devanagari/Jepang/
# Korea yang tidak kita bundel (Nyatet hanya butuh Latin). Tanpa aturan ini R8
# gagal di build rilis: "Missing class ...ChineseTextRecognizerOptions".
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
