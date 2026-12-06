# Next Board (uz.nextchess.org) — v1.11.0

Flutter: Shaxmat + Shashka, Online (Firestore) / Offline (AI, 2 kishi), Login (Email, Google, Mehmon), Reyting, Profil.

## Ishga tushirish
1. GitHub'ga yuklang (main branch) -> Actions -> "Build APK" -> artifact.
2. Firebase Console:
   - Authentication: Email/Password, Google, Anonymous yoqing
   - Firestore Database yarating, `firestore.rules` ni Rules bo'limiga qo'ying
   - Project settings -> Android app (uz.nextchess.org) -> SHA-1 qo'shing:
     B9:7E:00:3D:85:29:C5:CB:CE:89:6B:08:FE:BC:5A:0C:DA:4C:5F:DD
   - Yangi google-services.json ni yuklab oling va `android_overlay/app/google-services.json` o'rniga qo'ying

## Tillar va Telegram kanal
- Sozlamalar → **Til**: O‘zbekcha (lotin), Ўзбекча (кирилл), Русский, English. Tanlov saqlanadi
- Matnlar manba kodida o‘zbekcha (lotin) qoladi; `lib/i18n.dart` dagi `Text` vidjeti va `tr()` ularni o‘giradi (ruscha/inglizcha — lug‘atdan, kirilcha — avtomatik transliteratsiya)
- Yangi matn qo‘shsangiz, `lib/i18n.dart` dagi `_dict` ga `"o‘zbekcha": ["ruscha", "inglizcha"]` qo‘shing (o‘zgaruvchan qism uchun `{}` va `{1}`, `{2}`)
- Sozlamalar → **Telegram kanal**: `t.me/next_board` (bosilsa Telegram ochiladi)

## v1.11.0 — Clanlar
- **Clan yaratish**: nom (3–20 belgi, takrorlanmas), **clan haqida ma'lumot** (200 belgigacha), **davlat bayrog'i** (ro'yxatdan qidirib tanlanadi) va **clan rasmi** (galereyadan)
- Bitta clanda **ko'pi bilan 40 a'zo** (chegara ham ilovada, ham `firestore.rules` da tekshiriladi)
- Clan **belgisi (Title)** — [bayroq + clan nomi] o'yinchi ismi yonida chiqadi: profil, reyting jadvali, do'stlar ro'yxati, o'yin paneli. Bosilsa clan sahifasi ochiladi
- Bosh sahifada qalqon tugmasi va Profilda **Clan kartasi** orqali kiriladi. Clanlar ro'yxati: top (a'zolar soni bo'yicha) va nom bo'yicha qidirish
- Rahbar: tahrirlash, a'zoni chiqarish, rahbarlikni topshirish, clanni tarqatish. A'zo: qo'shilish / chiqish (rahbar chiqsa — rahbarlik eng eski a'zoga o'tadi, oxirgi a'zo chiqsa clan o'chadi)
- Rasm Firebase Storage'siz saqlanadi: 300x300 gacha kichraytirilib, base64 holida `clanPhotos/{id}` hujjatida (Blaze tarif kerak emas)
- Firestore: `clans/{id}` va `clanPhotos/{id}`, foydalanuvchi hujjatida `clanId`
- **MUHIM:** `firestore.rules` yangilandi — Firebase Console → Firestore → Rules ga yangi faylni qo'ying
- Yangi paket: `image_picker`

## v1.10.0 — Mavsumlar
- Har **14 kunda** barcha reytinglar 1200 ga qaytadi (mavsum 2026-12-03 00:00 Toshkent vaqtidan hisoblanadi)
- Reyting jadvalida "Mavsum tugashiga ..." hisoblagichi
- Mavsum yakunida o'rniga qarab tanga mukofoti: 1-o'rin 300, 2-o'rin 200, 3-o'rin 150, 4-10: 75, 11-50: 25
- Reyting maydonlari mavsumga bog'langan (`chessRating_s0`, `rating_s0` ...); eski maydonlar ishlatilmaydi

## v1.9.0 — Yangi o'yinlar
- **Qarshi shashka** (kim donalarini yo'qotsa yoki yura olmay qolsa — yutadi), **Reversi**, **4 qatorga**, **Gomoku** (15x15, 5 ta qator)
- Hammasida: online (reytingli), kompyuterga qarshi (3 daraja), ikki kishi, hotspot, do'stga chaqiriq, reyting jadvali va profil statistikasi
- O'yin tanlash ekrani yangilandi; reyting jadvalida o'yinlar bo'yicha gorizontal tablar
- Reversi'da yurish imkoni bo'lmasa navbat avtomatik o'tadi (xabar chiqadi)

## v1.8.0 — Hotspot multiplayer (internetsiz)
- Yangi rejim: **O'ynash → Hotspot**. Bitta telefon hotspot yoqib **Xona ochish**, ikkinchisi shu hotspotga ulanib **Qo'shilish** bosadi
- Ulanish to'g'ridan-to'g'ri telefondan telefonga (TCP, port 45454) — Firebase va internet shart emas, reyting/tanga o'zgarmaydi
- Qo'shilish: tarmoq avtomatik skanerlanadi va xona ro'yxatda chiqadi; chiqmasa host ko'rsatgan IP ni qo'lda kiritish mumkin
- Host rangni tanlaydi (oq / qora / tasodifiy), 5 daqiqalik soat, taslim bo'lish, chat, aloqa uzilsa ogohlantirish
- Shaxmat ham, shashka ham ishlaydi; yurish animatsiyalari online bilan bir xil

- Reytingsiz rejimlarda (kompyuterga qarshi, ikki kishi, hotspot) vaqt tanlanadi: Vaqtsiz / 3 / 5 / 10 daqiqa. Online (reytingli) o'yin 5 daqiqa bo'lib qoladi
- O'yin ovozlari: yurish, urish, o'yin tugashi (Sozlamalar → "O'yin ovozlari" bilan o'chirish mumkin)
- Hisobdan chiqishda tasdiqlash so'raladi; o'yinda navbat sizga kelganda "Yurish sizniki!" yozuvi chiqadi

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

## v1.7.3 — Yurish animatsiyasi
- Har bir yurishda dona katakdan katakka silliq suriladi (o'z yurishing, AI, onlayn raqib, mahalliy o'yin)
- Shaxmat: rokirovkada shoh bilan birga rok ham suriladi; yeyilgan dona (en passant ham) so'nib yo'qoladi; piyoda ferzga aylanishi surilish tugagach ko'rinadi
- Shashka: ko'p sakrashda dona zig-zag yo'l bo'ylab yuradi, yeyilgan donalar sakrash paytida so'nadi
- Ortga qaytarish (undo) va yangi o'yin animatsiyasiz, darhol almashadi
