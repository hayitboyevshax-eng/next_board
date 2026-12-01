# Next Board (uz.nextchess.org) — v1.7.2

Flutter: Shaxmat + Shashka, Online (Firestore) / Offline (AI, 2 kishi), Login (Email, Google, Mehmon), Reyting, Profil.

## Ishga tushirish
1. GitHub'ga yuklang (main branch) -> Actions -> "Build APK" -> artifact.
2. Firebase Console:
   - Authentication: Email/Password, Google, Anonymous yoqing
   - Firestore Database yarating, `firestore.rules` ni Rules bo'limiga qo'ying
   - Project settings -> Android app (uz.nextchess.org) -> SHA-1 qo'shing:
     B9:7E:00:3D:85:29:C5:CB:CE:89:6B:08:FE:BC:5A:0C:DA:4C:5F:DD
   - Yangi google-services.json ni yuklab oling va `android_overlay/app/google-services.json` o'rniga qo'ying

## v1.5.0 o'zgarishlari
- Shaxmat piyodalari rangi tuzatildi (oq — oq, qora — qora), shashka donalari ajralib turadi
- Yangi taxta ranglari, koordinatalar (a–h, 1–8), yurish/urish ko'rsatkichlari
- O'yinchi panellari: navbat yoritiladi, 30 soniyadan kam qolsa taymer qizil
- Bosh sahifa va o'yin tanlash ekrani yangilandi
- GitHub Actions: versiya pubspec.yaml dan olinadi, kesh, `flutter analyze`, PR da release yaratilmaydi

## v1.6.0 — Do'stlar
- Yangi **Do'stlar** bo'limi: username yoki ID orqali qidirish, do'stlik so'rovi, qabul/rad etish
- Do'st bilan **chat** va **Chaqirish** (shaxmat/shashka)
- Chaqiriq kelganda bildirishnoma: "Do'stingiz chaqiryapti" + **VS** ko'rinishidagi tasdiqlash oynasi (45 soniya)
- Qabul qilinsa match darhol boshlanadi, rad etilsa chaqiruvchiga xabar boradi
- **MUHIM:** `firestore.rules` yangilandi — Firebase Console → Firestore → Rules ga yangi faylni qo'ying
- Bildirishnomalar ilova ochiq yoki fonda bo'lganda ishlaydi (to'liq yopilgan ilova uchun FCM + Cloud Function kerak)

## v1.7.0 — Fonda doimiy ishlash
- Foreground xizmat (`flutter_foreground_task`): ilova yopilgan/fonda bo'lsa ham chaqiriq, do'st so'rovi va chat xabarlari bildirishnoma bo'lib keladi
- Sozlamalar → "Fonda doimiy ishlash" orqali yoqish/o'chirish mumkin (standart: yoqilgan)
- Telefon sozlamalarida (Realme/Oppo/Xiaomi/Samsung): Ilova → Batareya → "Cheklovsiz", "Avtomatik ishga tushirish"ni yoqing, ilovani so'nggi ilovalar ro'yxatida qulflang
- Hisobdan chiqilganda xizmat to'xtatiladi

## v1.7.1
- Status bar (bildirishnoma) ikonkasi: shaxmat shohi (`android_overlay/app/src/main/res/drawable/ic_stat_notify.xml`), oltin rang urg'usi bilan

## v1.7.2 — Yangi ikonkalar
- Ilova ikonkasi qayta chizildi: qora fon, oq ot, oltin poydevor; shaxmat taxtasi ishorasi; adaptive + round + **monochrome** (Android 13+ "Themed icons")
- Status bar ikonkasi endi ilova ikonkasidagi ot bilan bir xil (24dp, ko'z kesilgan, bildirishnoma rangi oltin)
