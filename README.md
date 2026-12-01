# Next Board (uz.nextchess.org) — v1.4.5

Flutter: Shaxmat + Shashka, Online (Firestore) / Offline (AI, 2 kishi), Login (Email, Google, Mehmon), Reyting, Profil.

## Ishga tushirish
1. GitHub'ga yuklang (main branch) -> Actions -> "Build APK" -> artifact.
2. Firebase Console:
   - Authentication: Email/Password, Google, Anonymous yoqing
   - Firestore Database yarating, `firestore.rules` ni Rules bo'limiga qo'ying
   - Project settings -> Android app (uz.nextchess.org) -> SHA-1 qo'shing:
     B9:7E:00:3D:85:29:C5:CB:CE:89:6B:08:FE:BC:5A:0C:DA:4C:5F:DD
   - Yangi google-services.json ni yuklab oling va `android_overlay/app/google-services.json` o'rniga qo'ying
