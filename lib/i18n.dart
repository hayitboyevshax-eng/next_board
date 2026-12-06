import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w show Text;
import 'package:shared_preferences/shared_preferences.dart';

/// Ilova tillari: O‘zbekcha (lotin), Ўзбекча (кирилл), Русский, English.
/// Barcha matnlar manba kodida o‘zbekcha (lotin) yozilgan. [Text] vidjeti va [tr]
/// ularni tanlangan tilga o‘giradi:
///  - ruscha / inglizcha: quyidagi lug‘atdan;
///  - kirilcha: lotinchadan avtomatik transliteratsiya.
enum AppLang { uz, uzCyrl, ru, en }

class LangCtl {
  static final lang = ValueNotifier<AppLang>(AppLang.uz);
  static const _k = 'app_lang';

  static const names = {
    AppLang.uz: 'O\u2018zbekcha (lotin)',
    AppLang.uzCyrl: '\u040E\u0437\u0431\u0435\u043A\u0447\u0430 (\u043A\u0438\u0440\u0438\u043B\u043B)',
    AppLang.ru: '\u0420\u0443\u0441\u0441\u043A\u0438\u0439',
    AppLang.en: 'English',
  };
  static String get label => names[lang.value]!;

  static Future<void> load() async {
    try {
      final v = (await SharedPreferences.getInstance()).getString(_k);
      lang.value = AppLang.values.firstWhere((l) => l.name == v, orElse: () => AppLang.uz);
      _cache.clear();
    } catch (_) {}
  }

  static Future<void> set(AppLang l) async {
    if (lang.value == l) return;
    lang.value = l;
    _cache.clear();
    _rebuildAll();
    try {
      await (await SharedPreferences.getInstance()).setString(_k, l.name);
    } catch (_) {}
  }

  static void _rebuildAll() {
    void v(Element e) {
      e.markNeedsBuild();
      e.visitChildren(v);
    }
    WidgetsBinding.instance.rootElement?.visitChildren(v);
  }
}

/// `Text` o‘rnini bosuvchi vidjet: matnni joriy tilga o‘giradi.
class Text extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final StrutStyle? strutStyle;
  final TextDirection? textDirection;
  final String? semanticsLabel;
  final TextScaler? textScaler;
  final TextWidthBasis? textWidthBasis;
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.strutStyle,
    this.textDirection,
    this.semanticsLabel,
    this.textScaler,
    this.textWidthBasis,
  });

  @override
  Widget build(BuildContext context) => w.Text(
        tr(data),
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        softWrap: softWrap,
        strutStyle: strutStyle,
        textDirection: textDirection,
        semanticsLabel: semanticsLabel,
        textScaler: textScaler,
        textWidthBasis: textWidthBasis,
      );
}

// ---------------------------------------------------------------- tarjima

final _cache = <String, String>{};

/// O‘zbekcha (lotin) matnni tanlangan tilga o‘giradi. Noma’lum matn o‘zgarishsiz qoladi.
String tr(String s) {
  final lang = LangCtl.lang.value;
  if (lang == AppLang.uz || s.isEmpty) return s;
  final ck = '${lang.index}|$s';
  final hit = _cache[ck];
  if (hit != null) return hit;
  final out = _translate(s, lang);
  if (_cache.length > 3000) _cache.clear();
  _cache[ck] = out;
  return out;
}

final _apos = RegExp("[\u2019\u02BB\u02BC`\u00B4']");
String _norm(String s) => s.replaceAll(_apos, '\u2018');

class _Tpl {
  final String key;
  final List<String> parts;
  final RegExp re;
  final List<String> v;
  _Tpl(this.key, this.parts, this.re, this.v);
}

List<_Tpl>? _tpls;
Map<String, List<String>>? _exact;

void _init() {
  if (_exact != null) return;
  _exact = {};
  final t = <_Tpl>[];
  _dict.forEach((k, v) {
    if (k.contains('{}')) {
      final parts = k.split('{}');
      final re = RegExp('^${parts.map(RegExp.escape).join('(.+?)')}\$', dotAll: true);
      t.add(_Tpl(k, parts, re, v));
    } else {
      _exact![k] = v;
    }
  });
  t.sort((a, b) =>
      b.parts.join().length.compareTo(a.parts.join().length));
  _tpls = t;
}

String _pick(List<String> v, AppLang l) => l == AppLang.ru ? v[0] : v[1];

String _lowerFirst(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

String _translate(String s, AppLang lang) {
  _init();
  final n = _norm(s);
  // 1) aniq moslik
  var v = _exact![n];
  if (v != null) return lang == AppLang.uzCyrl ? _cyr(n) : _pick(v, lang);
  // kichik harf bilan boshlansa (masalan gameNameLc) — bosh harfli kalitni qidiramiz
  if (n.isNotEmpty && n[0] != n[0].toUpperCase()) {
    final cap = n[0].toUpperCase() + n.substring(1);
    v = _exact![cap];
    if (v != null) {
      return lang == AppLang.uzCyrl ? _cyr(n) : _lowerFirst(_pick(v, lang));
    }
  }
  // 2) shablon ({} — o‘zgaruvchan qism)
  for (final t in _tpls!) {
    final m = t.re.firstMatch(n);
    if (m == null) continue;
    final caps = [for (var i = 1; i <= m.groupCount; i++) m.group(i)!];
    final tc = [for (final c in caps) tr(c)];
    if (lang == AppLang.uzCyrl) {
      final b = StringBuffer();
      for (var i = 0; i < t.parts.length; i++) {
        b.write(_cyr(t.parts[i]));
        if (i < tc.length) b.write(tc[i]);
      }
      return b.toString();
    }
    var r = _pick(t.v, lang);
    for (var i = 0; i < tc.length; i++) {
      r = r.replaceAll('{${i + 1}}', tc[i]);
    }
    return r;
  }
  return s;
}

// -------------------------------------------------- lotin -> kirill

const _keepLatin = {'ip', 'id', 'sha', 'wi', 'fi', 'google', 'firebase', 'firestore', 'next', 'board',
  'services', 'json', 'a', 'z', 'telegram', 'vs'};
const _cyrWords = {
  'online': '\u043E\u043D\u043B\u0430\u0439\u043D',
  'offline': '\u043E\u0444\u0444\u043B\u0430\u0439\u043D',
  'hotspot': '\u0445\u043E\u0442\u0441\u043F\u043E\u0442',
  'chat': '\u0447\u0430\u0442',
  'kompyuter': '\u043A\u043E\u043C\u043F\u044C\u044E\u0442\u0435\u0440',
  'kompyuterga': '\u043A\u043E\u043C\u043F\u044C\u044E\u0442\u0435\u0440\u0433\u0430',
  'username': '\u044E\u0437\u0435\u0440\u043D\u0435\u0439\u043C',
  'neon': '\u043D\u0435\u043E\u043D',
  'player': '\u043F\u043B\u0435\u0435\u0440',
};
final _wordRe = RegExp('[A-Za-z\u2018]+');

String _cyr(String s) => s.replaceAllMapped(_wordRe, (m) => _cyrWord(m.group(0)!));

String _cyrWord(String w) {
  final lw = w.toLowerCase();
  if (_keepLatin.contains(lw)) return w;
  final ov = _cyrWords[lw];
  if (ov != null) {
    if (w.length > 1 && w == w.toUpperCase()) return ov.toUpperCase();
    return w[0] == w[0].toUpperCase() ? ov[0].toUpperCase() + ov.substring(1) : ov;
  }
  final b = StringBuffer();
  var i = 0;
  while (i < w.length) {
    final c = w[i];
    final l = c.toLowerCase();
    final nx = i + 1 < w.length ? w[i + 1].toLowerCase() : '';
    final nx2 = i + 2 < w.length ? w[i + 2] : '';
    final up = c != l;
    String r;
    var step = 1;
    if (l == 'o' && nx == '\u2018') {
      r = '\u045E'; step = 2;
    } else if (l == 'g' && nx == '\u2018') {
      r = '\u0493'; step = 2;
    } else if (l == 's' && nx == 'h') {
      r = '\u0448'; step = 2;
    } else if (l == 'c' && nx == 'h') {
      r = '\u0447'; step = 2;
    } else if (l == 'y' && nx == 'o' && nx2 != '\u2018') {
      r = '\u0451'; step = 2;
    } else if (l == 'y' && nx == 'u') {
      r = '\u044E'; step = 2;
    } else if (l == 'y' && nx == 'a') {
      r = '\u044F'; step = 2;
    } else if (l == 'y' && nx == 'e') {
      r = '\u0435'; step = 2;
    } else {
      switch (l) {
        case 'a': r = '\u0430'; break;
        case 'b': r = '\u0431'; break;
        case 'c': r = '\u0446'; break;
        case 'd': r = '\u0434'; break;
        case 'e': r = i == 0 ? '\u044D' : '\u0435'; break;
        case 'f': r = '\u0444'; break;
        case 'g': r = '\u0433'; break;
        case 'h': r = '\u04B3'; break;
        case 'i': r = '\u0438'; break;
        case 'j': r = '\u0436'; break;
        case 'k': r = '\u043A'; break;
        case 'l': r = '\u043B'; break;
        case 'm': r = '\u043C'; break;
        case 'n': r = '\u043D'; break;
        case 'o': r = '\u043E'; break;
        case 'p': r = '\u043F'; break;
        case 'q': r = '\u049B'; break;
        case 'r': r = '\u0440'; break;
        case 's': r = '\u0441'; break;
        case 't': r = '\u0442'; break;
        case 'u': r = '\u0443'; break;
        case 'v': r = '\u0432'; break;
        case 'w': r = '\u0432'; break;
        case 'x': r = '\u0445'; break;
        case 'y': r = '\u0439'; break;
        case 'z': r = '\u0437'; break;
        case '\u2018': r = '\u044A'; break;
        default: r = c;
      }
    }
    // bosh harf: katta harfli so‘zda (CHAQIRIQ) hammasi katta, aks holda faqat birinchisi
    if (up) {
      final allCaps = w.length > 1 && w == w.toUpperCase();
      b.write((allCaps || i == 0) ? r.toUpperCase() : r);
    } else {
      b.write(r);
    }
    i += step;
  }
  return b.toString();
}

// ------------------------------------------------------- lug‘at (ru, en)

const _dict = <String, List<String>>{
  // --- Billiard ---
  "Raqib bilan ulanmoqda...": ["Подключение к сопернику...", "Connecting to opponent..."],
  "Taslim bo‘lasizmi?": ["Сдаться?", "Resign?"],
  "O‘yin tugaydi va mag‘lub hisoblanasiz.": ["Игра закончится, вам засчитают поражение.", "The game will end and you will lose."],
  "Raqib bilan aloqa uzildi": ["Связь с соперником потеряна", "Connection to opponent lost"],
  "9 shar": ["9 шаров", "9-ball"],
  "Billiard · 9 shar": ["Бильярд · 9 шаров", "Billiards · 9-ball"],
  "Xato: ": ["Ошибка: ", "Foul: "],
  "Billiard": ["Бильярд", "Billiards"],
  "Yengil versiya · 9 shar": ["Лёгкая версия · 9 шаров", "Lite version · 9-ball"],
  "Billiard hozircha faqat offline rejimida (yengil versiya)": ["Бильярд пока доступен только офлайн (лёгкая версия)", "Billiards is offline-only for now (lite version)"],
  "Yengil": ["Лёгкая", "Lite"],
  "Kuch": ["Сила", "Power"],
  "Zarba": ["Удар", "Shoot"],
  "Tayyor": ["Готово", "Done"],
  "Qayta o‘ynash": ["Играть снова", "Play again"],
  "1-o‘yinchi": ["Игрок 1", "Player 1"],
  "2-o‘yinchi": ["Игрок 2", "Player 2"],
  "Eng kichik raqamli sharga birinchi uring. 9-sharni cho‘ntakka tushirgan yutadi.": ["Сначала бейте по шару с наименьшим номером. Кто забьёт шар 9 — побеждает.", "Hit the lowest-numbered ball first. Pot the 9-ball to win."],
  "Oq sharni sudrab qo‘ying, so‘ng «Tayyor» ni bosing": ["Перетащите биток, затем нажмите «Готово»", "Drag the cue ball, then press “Done”"],
  "Navbat: {}": ["Ход: {1}", "Turn: {1}"],
  "Zo‘r! Navbat yana: {}": ["Отлично! Ход снова: {1}", "Nice! Shoots again: {1}"],
  "Yutdi: {}": ["Победа: {1}", "Winner: {1}"],
  "Xato: {}. Navbat: {}. Oq sharni qo‘ying": ["Фол: {1}. Ход: {2}. Поставьте биток", "Foul: {1}. Turn: {2}. Place the cue ball"],
  "Oq shar cho‘ntakka tushdi": ["Биток забит в лузу", "Cue ball potted"],
  "Hech qaysi shar urilmadi": ["Ни один шар не задет", "No ball was hit"],
  "Avval {}-sharga urish kerak edi": ["Сначала нужно ударить по шару {1}", "Ball {1} had to be hit first"],
  // ---- Daraja (Rank) tizimi ----
  "Piyoda": ["Пешка", "Pawn"],
  "Shogird": ["Ученик", "Apprentice"],
  "Havaskor": ["Любитель", "Amateur"],
  "Bronza": ["Бронза", "Bronze"],
  "Kumush": ["Серебро", "Silver"],
  "Platina": ["Платина", "Platinum"],
  "Safir": ["Сапфир", "Sapphire"],
  "Ametist": ["Аметист", "Amethyst"],
  "Ustoz": ["Мастер", "Master"],
  "Grossmeyster": ["Гроссмейстер", "Grandmaster"],
  "Chempion": ["Чемпион", "Champion"],
  "Afsona": ["Легенда", "Legend"],
  "Darajalar": ["Ранги", "Ranks"],
  "Barcha darajalar": ["Все ранги", "All ranks"],
  "Eng yuqori daraja!": ["Высший ранг!", "Top rank!"],
  "Keyingi: {}": ["Следующий: {1}", "Next: {1}"],
  "{}-daraja": ["{1}-й ранг", "Rank {1}"],
  "Boshlang‘ich daraja": ["Начальный ранг", "Starting rank"],
  "{} ⭐ kerak": ["Нужно {1} ⭐", "{1} ⭐ needed"],
  "Siz": ["Вы", "You"],
  "Keyingi darajaga o‘tish uchun 3 ta ⭐ to‘plang": ["Соберите 3 ⭐ для перехода на следующий ранг", "Collect 3 ⭐ to reach the next rank"],
  "YANGI DARAJA!": ["НОВЫЙ РАНГ!", "NEW RANK!"],
  "Davom etish": ["Продолжить", "Continue"],
  "Darajalar yulduzlar (⭐) soniga qarab beriladi. Onlayn g‘alaba — 8 ⭐, kompyuterga qarshi g‘alaba — 2 ⭐. Yangi darajaga yetganingizda tanga mukofoti olasiz.": ["Ранги выдаются по количеству звёзд (⭐). Победа онлайн — 8 ⭐, победа над компьютером — 2 ⭐. За достижение нового ранга вы получаете монеты.", "Ranks are earned with stars (⭐). An online win gives 8 ⭐, a win against the computer gives 2 ⭐. Reaching a new rank rewards you with coins."],
  "Yo‘lingiz boshlandi: dastlabki emblema": ["Путь начался: первая эмблема", "Your journey begins: first emblem"],
  "Yashil emblema + 25 tanga": ["Зелёная эмблема + 25 монет", "Green emblem + 25 coins"],
  "Firuza emblema + 30 tanga": ["Бирюзовая эмблема + 30 монет", "Turquoise emblem + 30 coins"],
  "Ichki hoshiyali emblema + 40 tanga": ["Эмблема с внутренней рамкой + 40 монет", "Emblem with inner frame + 40 coins"],
  "Yaltiroq kumush emblema + 50 tanga": ["Блестящая серебряная эмблема + 50 монет", "Shiny silver emblem + 50 coins"],
  "Oltin emblema + 75 tanga": ["Золотая эмблема + 75 монет", "Gold emblem + 75 coins"],
  "Qanotli emblema + 100 tanga": ["Эмблема с крыльями + 100 монет", "Winged emblem + 100 coins"],
  "Zumrad qanotli emblema + 125 tanga": ["Изумрудная эмблема с крыльями + 125 монет", "Emerald winged emblem + 125 coins"],
  "Yoqut qanotli emblema + 150 tanga": ["Рубиновая эмблема с крыльями + 150 монет", "Ruby winged emblem + 150 coins"],
  "Nur taratadigan (pulsatsiya) emblema + 200 tanga": ["Пульсирующая светящаяся эмблема + 200 монет", "Pulsing glowing emblem + 200 coins"],
  "Aylanuvchi uchqunlar + 250 tanga": ["Вращающиеся искры + 250 монет", "Orbiting sparkles + 250 coins"],
  "Alanga belgili emblema, nur va uchqunlar + 300 tanga": ["Эмблема с пламенем, сияние и искры + 300 монет", "Flame emblem, glow and sparkles + 300 coins"],
  "Toj taqilgan emblema + 400 tanga": ["Эмблема с короной + 400 монет", "Crowned emblem + 400 coins"],
  "Oltin tojli chempion emblemasi + 500 tanga": ["Эмблема чемпиона с золотой короной + 500 монет", "Champion emblem with a golden crown + 500 coins"],
  "Kamalak aylanuvchi hoshiya, toj, qanot va nur + 1000 tanga": ["Радужная вращающаяся рамка, корона, крылья и сияние + 1000 монет", "Rainbow rotating frame, crown, wings and glow + 1000 coins"],
  "Oq": ["Белые", "White"],
  "Qora": ["Чёрные", "Black"],
  "Shaxmat": ["Шахматы", "Chess"],
  "Shashka": ["Шашки", "Checkers"],
  "Strategiya va aql o‘yini": ["Игра стратегии и ума", "A game of strategy and wit"],
  "Oddiy, lekin qiziqarli": ["Просто, но увлекательно", "Simple but fun"],
  "Firebase xatosi:\n{}": ["Ошибка Firebase:\n{1}", "Firebase error:\n{1}"],
  "Ma‘lumotlar bazasiga ulanib bo‘lmadi.\nFirestore yoqilganini va qoidalarni tekshiring.\n\n{}": ["Не удалось подключиться к базе данных.\nПроверьте, что Firestore включён и правила опубликованы.\n\n{1}", "Could not connect to the database.\nCheck that Firestore is enabled and the rules are published.\n\n{1}"],
  "Qaysi o‘yinga chaqirasiz?": ["В какую игру пригласить?", "Which game do you invite to?"],
  "Xatolik: {}": ["Ошибка: {1}", "Error: {1}"],
  "Do‘stingiz chaqiriqni rad etdi": ["Друг отклонил приглашение", "Your friend declined the invitation"],
  "Do‘stingiz javob bermadi": ["Друг не ответил", "Your friend didn’t respond"],
  "Do‘st": ["Друг", "Friend"],
  "CHAQIRIQ YUBORILDI": ["ПРИГЛАШЕНИЕ ОТПРАВЛЕНО", "INVITATION SENT"],
  "{}  •  5 daqiqa": ["{1}  •  5 минут", "{1}  •  5 minutes"],
  "{} soniya": ["{1} сек.", "{1} sec"],
  "Bekor qilish": ["Отмена", "Cancel"],
  "Xabar yuborilmadi": ["Сообщение не отправлено", "Message not sent"],
  "Chaqirish": ["Пригласить", "Invite"],
  "Hozircha xabarlar yo‘q.\nBirinchi bo‘lib yozing!": ["Сообщений пока нет.\nНапишите первым!", "No messages yet.\nBe the first to write!"],
  "Xabar yozing...": ["Напишите сообщение...", "Write a message..."],
  "Foydalanuvchi topilmadi": ["Пользователь не найден", "User not found"],
  "Do‘stlikdan o‘chirish": ["Удалить из друзей", "Remove friend"],
  "{} do‘stlar ro‘yxatidan o‘chirilsinmi?": ["Удалить {1} из списка друзей?", "Remove {1} from your friends list?"],
  "Yo‘q": ["Нет", "No"],
  "Ha": ["Да", "Yes"],
  "O‘chirish": ["Удалить", "Remove"],
  "Xatolik yuz berdi": ["Произошла ошибка", "An error occurred"],
  "Username nusxalandi": ["Username скопирован", "Username copied"],
  "Sizning username": ["Ваш username", "Your username"],
  "Username yoki UID bo‘yicha qidirish": ["Поиск по username или UID", "Search by username or UID"],
  "Player": ["Игрок", "Player"],
  "Qo‘shish": ["Добавить", "Add"],
  "Do‘st so‘rovlari": ["Заявки в друзья", "Friend requests"],
  "Do‘stlarim": ["Мои друзья", "My friends"],
  "Hozircha do‘stlar yo‘q.\nYuqoridan username orqali qidirib qo‘shing.": ["Друзей пока нет.\nНайдите друга по username выше и добавьте.", "No friends yet.\nSearch by username above and add one."],
  "O‘chirish uchun do‘stni uzoq bosing": ["Чтобы удалить, нажмите и удерживайте друга", "Long-press a friend to remove"],
  "Do‘stlar": ["Друзья", "Friends"],
  "Raqib": ["Соперник", "Opponent"],
  "Kompyuter": ["Компьютер", "Computer"],
  "Vaqt tugadi": ["Время вышло", "Time is up"],
  "Yakunlandi": ["Завершено", "Finished"],
  "Taslim bo‘ldi": ["Сдался", "Resigned"],
  "Raqib taslim bo‘ldi": ["Соперник сдался", "Opponent resigned"],
  "Aloqa uzildi": ["Связь потеряна", "Connection lost"],
  "Raqib bilan aloqa yo‘qoldi. Hotspot / Wi-Fi ulanishini tekshiring.": ["Связь с соперником потеряна. Проверьте подключение к хотспоту / Wi-Fi.", "Lost connection to the opponent. Check your hotspot / Wi-Fi connection."],
  "Bosh sahifa": ["На главную", "Home"],
  "Yurish uchun joy yo‘q — navbat o‘tdi": ["Нет доступных ходов — ход переходит", "No place to move — turn passes"],
  "Sizda yurish yo‘q — navbat o‘tdi": ["У вас нет ходов — ход пропущен", "You have no moves — turn passed"],
  "Raqibda yurish yo‘q — navbat sizda": ["У соперника нет ходов — ваш ход", "Opponent has no moves — your turn"],
  "Durang": ["Ничья", "Draw"],
  "{} g‘alaba qildi!": ["{1} победили!", "{1} wins!"],
  "Mag‘lubiyat": ["Поражение", "Defeat"],
  "Taslim bo‘lish": ["Сдаться", "Resign"],
  "Haqiqatan ham taslim bo‘lasizmi?": ["Вы действительно хотите сдаться?", "Do you really want to resign?"],
  "Chiqish": ["Выйти", "Leave"],
  "Chiqsangiz, taslim bo‘lgan hisoblanasiz.": ["Если выйдете, вам засчитается поражение.", "If you leave, you will be counted as resigned."],
  "O‘yin tugatiladi. Chiqasizmi?": ["Игра будет завершена. Выйти?", "The game will end. Leave?"],
  "Yurishni qaytarish": ["Отменить ход", "Undo move"],
  "Yangi o‘yin": ["Новая игра", "New game"],
  "Chat faqat online yoki hotspot o‘yinda mavjud": ["Чат доступен только в онлайн- или хотспот-игре", "Chat is only available in online or hotspot games"],
  "Yurish sizniki!": ["Ваш ход!", "Your move!"],
  "Olish majburiy!": ["Бить обязательно!", "Capture is mandatory!"],
  "Qaytarish": ["Отмена", "Undo"],
  "Raqibga so‘rov yuborildi…": ["Запрос отправлен сопернику…", "Request sent to opponent…"],
  "Raqib javob bermadi": ["Соперник не ответил", "Opponent did not respond"],
  "Raqib rozi bo‘ldi — yurish qaytarildi": ["Соперник согласился — ход отменён", "Opponent agreed — move undone"],
  "Raqib rad etdi": ["Соперник отказал", "Opponent declined"],
  "Raqib kutilmoqda...": ["Ожидание соперника...", "Waiting for opponent..."],
  "Chat": ["Чат", "Chat"],
  "Yana": ["Ещё", "More"],
  "Xabarlar yo‘q": ["Нет сообщений", "No messages"],
  "Online": ["Онлайн", "Online"],
  "Offline": ["Офлайн", "Offline"],
  "Hotspot": ["Хотспот", "Hotspot"],
  "Boshqa o‘yinchilar bilan, reytingli o‘yin": ["С другими игроками, рейтинговая игра", "Against other players, ranked game"],
  "Kompyuterga qarshi yoki ikki kishi bitta telefonda": ["Против компьютера или вдвоём на одном телефоне", "Against the computer or two players on one phone"],
  "Bitta hotspot orqali ikki telefon, internetsiz": ["Два телефона через один хотспот, без интернета", "Two phones via one hotspot, no internet"],
  "Reytingli": ["Рейтинговая", "Ranked"],
  "5 daqiqa": ["5 минут", "5 minutes"],
  "3 daraja": ["3 уровня", "3 levels"],
  "2 kishi": ["2 игрока", "2 players"],
  "Internetsiz": ["Без интернета", "No internet"],
  "O‘yin tanlang": ["Выберите игру", "Choose a game"],
  "{} — O‘ynash": ["{1} — Играть", "{1} — Play"],
  "O‘yin tarixi": ["История игр", "Game history"],
  "Hali o‘yinlar yo‘q": ["Игр пока нет", "No games yet"],
  "G‘alaba": ["Победа", "Win"],
  "Salom, {}": ["Привет, {1}", "Hello, {1}"],
  "o‘yinchi": ["игрок", "player"],
  "Bugun qaysi o‘yinni o‘ynaymiz?": ["Во что сыграем сегодня?", "Which game shall we play today?"],
  "O‘ynash": ["Играть", "Play"],
  "Reyting": ["Рейтинг", "Ranking"],
  "Do‘kon": ["Магазин", "Shop"],
  "Profil": ["Профиль", "Profile"],
  "Sozlama": ["Настройки", "Settings"],
  "Bosh": ["Главная", "Home"],
  "IP manzilni to‘g‘ri kiriting (masalan 192.168.43.1)": ["Введите IP-адрес правильно (например, 192.168.43.1)", "Enter a valid IP address (e.g. 192.168.43.1)"],
  "{}  •  siz {} tomonda  •  {}": ["{1}  •  вы играете: {2}  •  {3}", "{1}  •  you play {2}  •  {3}"],
  "Sizning IP manzilingiz": ["Ваш IP-адрес", "Your IP address"],
  "Topilmadi — hotspot yoqilganini tekshiring": ["Не найден — проверьте, включён ли хотспот", "Not found — check that hotspot is on"],
  "IP nusxalandi": ["IP скопирован", "IP copied"],
  "Do‘stingiz nima qiladi?": ["Что делает ваш друг?", "What does your friend do?"],
  "Sizning hotspotingizga Wi-Fi orqali ulanadi": ["Подключается к вашему хотспоту по Wi-Fi", "Connects to your hotspot via Wi-Fi"],
  "Ilovada: O‘ynash → Hotspot → Qo‘shilish": ["В приложении: Играть → Хотспот → Присоединиться", "In the app: Play → Hotspot → Join"],
  "Ro‘yxatda sizning xonangiz chiqadi (yoki IP ni qo‘lda kiritadi)": ["В списке появится ваша комната (или он введёт IP вручную)", "Your room appears in the list (or they enter the IP manually)"],
  "{} — xona ochish": ["{1} — создание комнаты", "{1} — create room"],
  "Avval telefoningizda Hotspotni yoqing": ["Сначала включите хотспот на телефоне", "First turn on Hotspot on your phone"],
  "Siz qaysi tomondan o‘ynaysiz?": ["За какую сторону вы играете?", "Which side do you play?"],
  "Tasodifiy": ["Случайно", "Random"],
  "Vaqt": ["Время", "Time"],
  "Xonani ochish": ["Открыть комнату", "Open room"],
  "Eslatma: ikkala telefon bitta hotspot / Wi-Fi tarmog‘ida bo‘lishi kerak. Internet shart emas.": ["Примечание: оба телефона должны быть в одной сети хотспота / Wi-Fi. Интернет не нужен.", "Note: both phones must be on the same hotspot / Wi-Fi network. Internet is not required."],
  "Topilgan xonalar": ["Найденные комнаты", "Rooms found"],
  "Xona topilmadi. Hotspotga ulanganingizni tekshiring yoki IP ni qo‘lda kiriting.": ["Комната не найдена. Проверьте подключение к хотспоту или введите IP вручную.", "No room found. Check your hotspot connection or enter the IP manually."],
  "IP orqali ulanish": ["Подключение по IP", "Connect via IP"],
  "Xona ochgan do‘stingizdagi IP manzilni kiriting": ["Введите IP-адрес друга, открывшего комнату", "Enter the IP address of the friend who opened the room"],
  "Ulanish": ["Подключиться", "Connect"],
  "Avval telefoningizda Hotspotni yoqing, keyin xona oching. Internet shart emas.": ["Сначала включите хотспот на телефоне, затем создайте комнату. Интернет не нужен.", "First turn on Hotspot on your phone, then create a room. No internet needed."],
  "Hotspotingizga Wi-Fi orqali ulanadi": ["Подключается к вашему хотспоту по Wi-Fi", "Connects to your hotspot via Wi-Fi"],
  "Hotspot → Qo‘shilish: xonangiz o‘zi chiqadi (yoki IP ni kiritadi)": ["Хотспот → Присоединиться: ваша комната появится сама (или он введёт IP)", "Hotspot → Join: your room shows up on its own (or they enter the IP)"],
  "Do‘stingiz hotspotiga Wi-Fi orqali ulaning, so‘ng quyidan uning xonasini tanlang.": ["Подключитесь к хотспоту друга по Wi-Fi, затем выберите его комнату ниже.", "Connect to your friend's hotspot via Wi-Fi, then pick their room below."],
  "Xona topilmadi. Hotspotga ulanganingizni tekshiring.": ["Комната не найдена. Проверьте подключение к хотспоту.", "No room found. Check that you are connected to the hotspot."],
  "Yoki IP orqali ulaning": ["Или подключитесь по IP", "Or connect by IP"],
  "Hotspot o‘yin": ["Игра по хотспоту", "Hotspot game"],
  "Xona ochish": ["Открыть комнату", "Open room"],
  "Avval xonani bekor qiling": ["Сначала отмените комнату", "Cancel the room first"],
  "Aniqlanmoqda...": ["Определяется...", "Detecting..."],
  "Qo‘shilish": ["Присоединиться", "Join"],
  "Umumiy": ["Общий", "Overall"],
  "Mavsum tugashiga {} · keyin reyting 1200 ga qaytadi": ["До конца сезона {1} · затем рейтинг сбросится до 1200", "Season ends in {1} · then ratings reset to 1200"],
  "Reytingni yuklab bo‘lmadi": ["Не удалось загрузить рейтинг", "Couldn’t load the ranking"],
  "Sizning o‘rningiz": ["Ваше место", "Your rank"],
  "Sizning o‘rningiz: {}-o‘rin": ["Ваше место: {1}", "Your rank: #{1}"],
  "Username va parolni kiriting": ["Введите username и пароль", "Enter username and password"],
  "Username 3-20 ta belgi: a-z, 0-9, _ yoki .": ["Username: 3–20 символов: a-z, 0-9, _ или .", "Username: 3–20 characters: a-z, 0-9, _ or ."],
  "Parol kamida 6 ta belgidan iborat bo‘lsin": ["Пароль должен содержать не менее 6 символов", "Password must be at least 6 characters"],
  "Ismingiz (ixtiyoriy)": ["Ваше имя (необязательно)", "Your name (optional)"],
  "Username": ["Username", "Username"],
  "Parol": ["Пароль", "Password"],
  "Ro‘yxatdan o‘tish": ["Регистрация", "Sign up"],
  "Kirish": ["Войти", "Sign in"],
  "Akkauntingiz bormi? Kirish": ["Есть аккаунт? Войти", "Have an account? Sign in"],
  "Akkaunt yo‘qmi? Ro‘yxatdan o‘ting": ["Нет аккаунта? Зарегистрируйтесь", "No account? Sign up"],
  "Google bilan kirish": ["Войти через Google", "Sign in with Google"],
  "Mehmon sifatida davom etish": ["Продолжить как гость", "Continue as guest"],
  "yoki": ["или", "or"],
  "Oson": ["Лёгкий", "Easy"],
  "O‘rta": ["Средний", "Medium"],
  "Qiyin": ["Сложный", "Hard"],
  "Offline o‘yin": ["Офлайн-игра", "Offline game"],
  "Kompyuterga qarshi": ["Против компьютера", "Vs computer"],
  "Qiyinchilik darajasini tanlang": ["Выберите уровень сложности", "Choose difficulty level"],
  "Boshlash": ["Начать", "Start"],
  "Ikki kishi": ["Два игрока", "Two players"],
  "Do‘stingiz bilan o‘ynang": ["Играйте с другом", "Play with your friend"],
  "UID yoki username kiriting": ["Введите UID или username", "Enter UID or username"],
  "O‘yinchi topilmadi": ["Игрок не найден", "Player not found"],
  "Xona kodini kiriting": ["Введите код комнаты", "Enter the room code"],
  "Tasodifiy raqib bilan": ["Со случайным соперником", "Play a random opponent"],
  "Raqib avtomatik topiladi · reytingli": ["Соперник подбирается автоматически · рейтинговая", "Opponent is found automatically · ranked"],
  "Tugmani bosing — tizim sizga boshqa o‘yinchini topadi va o‘yin darhol boshlanadi. G‘alaba uchun reyting yulduzlari (⭐) beriladi.": ["Нажмите — система найдёт вам другого игрока, и игра сразу начнётся. За победу даются рейтинговые звёзды (⭐).", "Tap to be matched with another player and start right away. Wins earn rating stars (⭐)."],
  "Tezkor o‘yin": ["Быстрая игра", "Quick game"],
  "Reytingli · raqib avtomatik topiladi": ["Рейтинговая · соперник подбирается автоматически", "Ranked · opponent is matched automatically"],
  "O‘yinchini qidirish": ["Поиск игрока", "Find a player"],
  "UID yoki username bo‘yicha profil va statistikani ko‘ring": ["Смотрите профиль и статистику по UID или username", "View profile and stats by UID or username"],
  "13381 yoki @id13381": ["13381 или @id13381", "13381 or @id13381"],
  "Do‘st bilan o‘ynash": ["Игра с другом", "Play with a friend"],
  "Xona oching va kodni do‘stingizga yuboring": ["Откройте комнату и отправьте код другу", "Open a room and send the code to your friend"],
  "Xona yaratish": ["Создать комнату", "Create room"],
  "yoki kod bilan qo‘shiling": ["или присоединитесь по коду", "or join with a code"],
  "Xona kodi": ["Код комнаты", "Room code"],
  "Online o‘yin": ["Онлайн-игра", "Online game"],
  "Online: {}": ["Онлайн: {1}", "Online: {1}"],
  "Mehmon sifatida kirgansiz": ["Вы вошли как гость", "You signed in as a guest"],
  "Reyting va tangalar saqlanib qolishi uchun hisobingizga kiring": ["Войдите в аккаунт, чтобы сохранить рейтинг и монеты", "Sign in to keep your rating and coins"],
  "Mavsumdagi o‘rni": ["Место в сезоне", "Season rank"],
  "Jami o‘yinlar": ["Всего игр", "Total games"],
  "Duranglar": ["Ничьи", "Draws"],
  "G‘alaba foizi": ["Процент побед", "Win rate"],
  "{} reytingi": ["Рейтинг ({1})", "{1} rating"],
  "Do‘st qo‘shish": ["Добавить в друзья", "Add friend"],
  "Mehmon  •  UID: {}": ["Гость  •  UID: {1}", "Guest  •  UID: {1}"],
  "Username o‘zgartirish": ["Изменить username", "Change username"],
  "Faqat a–z, 0–9, _ va nuqta. 3–20 ta belgi.": ["Только a–z, 0–9, _ и точка. 3–20 символов.", "Only a–z, 0–9, _ and dot. 3–20 characters."],
  "Username 3–20 ta belgi: a–z, 0–9, _ va nuqta": ["Username: 3–20 символов, a–z, 0–9, _ и точка", "Username: 3–20 characters, a–z, 0–9, _ and dot"],
  "Username faqat raqamlardan iborat bo‘lmasin": ["Username не должен состоять только из цифр", "Username can't be digits only"],
  "Mukofotlar": ["Награды", "Rewards"],
  "Statistika": ["Статистика", "Statistics"],
  "Sozlamalar": ["Настройки", "Settings"],
  "G‘alabalar": ["Победы", "Wins"],
  "Mag‘lubiyatlar": ["Поражения", "Losses"],
  "Tangalar": ["Монеты", "Coins"],
  "Yulduzlar": ["Звёзды", "Stars"],
  "O‘yinlar": ["Игры", "Games"],
  "Ismni o‘zgartirish": ["Изменить имя", "Change name"],
  "Bekor": ["Отмена", "Cancel"],
  "Saqlash": ["Сохранить", "Save"],
  "Reyting {}": ["Рейтинг {1}", "Rating {1}"],
  "Siz hozir: {}": ["Сейчас у вас: {1}", "You now have: {1}"],
  "Yana o‘ynash": ["Играть ещё", "Play again"],
  "Mehmon akkaunt": ["Гостевой аккаунт", "Guest account"],
  "Versiya": ["Версия", "Version"],
  "Paket": ["Пакет", "Package"],
  "Hisobdan chiqish": ["Выйти из аккаунта", "Sign out"],
  "Rostdan ham hisobingizdan chiqmoqchimisiz?": ["Вы действительно хотите выйти из аккаунта?", "Are you sure you want to sign out?"],
  "Ha, chiqish": ["Да, выйти", "Yes, sign out"],
  "O‘yin ovozlari": ["Звуки игры", "Game sounds"],
  "Yurish, urish va o‘yin tugashi ovozi": ["Звуки хода, взятия и конца игры", "Sounds for moves, captures and game end"],
  "Fonda doimiy ishlash": ["Постоянная работа в фоне", "Always run in background"],
  "Ilova yopiq bo‘lsa ham chaqiriq va xabarlar keladi. Telefon sozlamalarida “Avtomatik ishga tushirish” va “Batareya cheklovsiz” ni yoqing.": ["Приглашения и сообщения приходят, даже когда приложение закрыто. В настройках телефона включите «Автозапуск» и «Без ограничений батареи».", "Invitations and messages arrive even when the app is closed. In your phone settings, enable “Autostart” and “Unrestricted battery”."],
  "Mavzu": ["Тема", "Theme"],
  "Tizim": ["Системная", "System"],
  "Yorug‘": ["Светлая", "Light"],
  "Qorong‘u": ["Тёмная", "Dark"],
  "Til": ["Язык", "Language"],
  "Tilni tanlang": ["Выберите язык", "Choose language"],
  "Telegram kanal": ["Telegram-канал", "Telegram channel"],
  "Havola nusxalandi": ["Ссылка скопирована", "Link copied"],
  "{}-mavsum yakunlandi": ["Сезон {1} завершён", "Season {1} has ended"],
  "Siz {}-o‘rinni egalladingiz (reyting {}).": ["Вы заняли {1} место (рейтинг {2}).", "You finished in place #{1} (rating {2})."],
  "Mukofot: +{} tanga": ["Награда: +{1} монет", "Reward: +{1} coins"],
  "Yangi mavsum boshlandi — reyting 1200 ga qaytdi.": ["Начался новый сезон — рейтинг сброшен до 1200.", "A new season has begun — ratings reset to 1200."],
  "Zo‘r!": ["Отлично!", "Awesome!"],
  "Donalar": ["Фигуры", "Pieces"],
  "Ramka": ["Рамка", "Frame"],
  "Ism rangi": ["Цвет имени", "Name color"],
  "{} sotib olindi va tanlandi": ["{1}: куплено и выбрано", "{1} purchased and selected"],
  "Tanlangan": ["Выбрано", "Selected"],
  "Tanlash": ["Выбрать", "Select"],
  "tanga — o‘yin yutib toping": ["монет — зарабатывайте, выигрывая", "coins — earn them by winning games"],
  "Klassik": ["Классика", "Classic"],
  "Yog‘och": ["Дерево", "Wood"],
  "Oltin": ["Золото", "Gold"],
  "Muz": ["Лёд", "Ice"],
  "Neon": ["Неон", "Neon"],
  "Oddiy": ["Обычный", "Plain"],
  "Zumrad": ["Изумруд", "Emerald"],
  "Yoqut": ["Рубин", "Ruby"],
  "Shoh": ["Королевский", "Royal"],
  "Yalpiz": ["Мята", "Mint"],
  "Osmon": ["Небо", "Sky"],
  "Atirgul": ["Роза", "Rose"],
  "Allaqachon sotib olingan": ["Уже куплено", "Already purchased"],
  "Tangalar yetarli emas": ["Недостаточно монет", "Not enough coins"],
  "Chaqiriq eskirgan: {}": ["Приглашение устарело: {1}", "Invitation expired: {1}"],
  "DO‘STINGIZ CHAQIRYAPTI": ["ДРУГ ПРИГЛАШАЕТ", "YOUR FRIEND IS INVITING YOU"],
  "Rad etish": ["Отклонить", "Decline"],
  "Qabul qilish": ["Принять", "Accept"],
  "Raqib kutilmoqda": ["Ожидание соперника", "Waiting for opponent"],
  "Raqib qidirilmoqda...": ["Поиск соперника...", "Searching for opponent..."],
  "Kod nusxalandi": ["Код скопирован", "Code copied"],
  "Kodni do‘stingizga yuboring": ["Отправьте код другу", "Send the code to your friend"],
  "Username noto‘g‘ri kiritilgan": ["Некорректный username", "Invalid username"],
  "Username yoki parol noto‘g‘ri": ["Неверный username или пароль", "Incorrect username or password"],
  "Bu username band, boshqasini tanlang": ["Этот username занят, выберите другой", "This username is taken, choose another"],
  "Internet aloqasi yo‘q": ["Нет подключения к интернету", "No internet connection"],
  "Bu kirish usuli Firebase‘da yoqilmagan": ["Этот способ входа не включён в Firebase", "This sign-in method is not enabled in Firebase"],
  "Juda ko‘p urinish. Birozdan so‘ng qayta urining": ["Слишком много попыток. Повторите чуть позже", "Too many attempts. Try again shortly"],
  "Firestore ruxsat bermadi (rules e‘lon qilinmagan)": ["Firestore отказал в доступе (правила не опубликованы)", "Firestore denied access (rules not published)"],
  "Firestore indeks kerak: {}": ["Нужен индекс Firestore: {1}", "Firestore index required: {1}"],
  "Google kirish sozlanmagan (SHA-1 / google-services.json)": ["Вход через Google не настроен (SHA-1 / google-services.json)", "Google sign-in is not configured (SHA-1 / google-services.json)"],
  "Fon xizmati": ["Фоновая служба", "Background service"],
  "Chaqiriq va xabarlarni qabul qilish uchun": ["Для получения приглашений и сообщений", "For receiving invitations and messages"],
  "Do‘st chaqiriqlari va xabarlar kutilmoqda": ["Ожидание приглашений друзей и сообщений", "Waiting for friend invitations and messages"],
  "Do‘stingiz chaqiryapti!": ["Друг приглашает вас!", "Your friend is inviting you!"],
  "{} (@{}) sizni {} o‘yiniga chaqirmoqda": ["{1} (@{2}) приглашает вас в игру: {3}", "{1} (@{2}) invites you to play {3}"],
  "Yangi do‘st so‘rovi": ["Новая заявка в друзья", "New friend request"],
  "{} (@{}) sizni do‘st sifatida qo‘shmoqchi": ["{1} (@{2}) хочет добавить вас в друзья", "{1} (@{2}) wants to add you as a friend"],
  "Foydalanuvchi": ["Пользователь", "User"],
  "Chaqiriqlar, do‘st so‘rovlari va xabarlar": ["Приглашения, заявки в друзья и сообщения", "Invitations, friend requests and messages"],
  "Bu o‘zingizning akkauntingiz": ["Это ваш собственный аккаунт", "This is your own account"],
  "Allaqachon do‘stsiz": ["Вы уже друзья", "You are already friends"],
  "Endi do‘stsiz!": ["Теперь вы друзья!", "You are now friends!"],
  "So‘rov allaqachon yuborilgan": ["Заявка уже отправлена", "Request already sent"],
  "So‘rov yuborildi": ["Заявка отправлена", "Request sent"],
  "Ulanib bo‘lmadi. IP manzilni va bir xil hotspotda ekaningizni tekshiring": ["Не удалось подключиться. Проверьте IP-адрес и что вы в одной сети хотспота", "Couldn’t connect. Check the IP address and that you are on the same hotspot"],
  "Ulanish uzildi": ["Соединение разорвано", "Connection dropped"],
  "Xona band": ["Комната занята", "Room is busy"],
  "Host javob bermadi. Qayta urinib ko‘ring": ["Хост не ответил. Попробуйте ещё раз", "Host didn’t respond. Try again"],
  "Portni ochib bo‘lmadi. Ilovani qayta ishga tushiring": ["Не удалось открыть порт. Перезапустите приложение", "Couldn’t open the port. Restart the app"],
  "Xona topilmadi": ["Комната не найдена", "Room not found"],
  "Bu sizning xonangiz": ["Это ваша комната", "This is your room"],
  "Xona band yoki yopilgan": ["Комната занята или закрыта", "Room is busy or closed"],
  "{} kun {} soat": ["{1} дн. {2} ч.", "{1}d {2}h"],
  "{} soat {} daqiqa": ["{1} ч. {2} мин.", "{1}h {2}m"],
  "{} daqiqa": ["{1} мин.", "{1} min"],
  "Vaqtsiz": ["Без времени", "No limit"],
  "{} daq": ["{1} мин", "{1} min"],
  "Oq donalar": ["Белые фигуры", "White pieces"],
  "Qora donalar": ["Чёрные фигуры", "Black pieces"],
  // ---- Clanlar ----
  "Clanlar": ["Кланы", "Clans"],
  "Clan": ["Клан", "Clan"],
  "Mening clanim": ["Мой клан", "My clan"],
  "Clan yaratish": ["Создать клан", "Create clan"],
  "Clanni tahrirlash": ["Редактировать клан", "Edit clan"],
  "Clan nomi": ["Название клана", "Clan name"],
  "Clan haqida": ["О клане", "About the clan"],
  "Clan haqida ma‘lumot": ["Информация о клане", "Clan info"],
  "Ma‘lumot kiritilmagan": ["Информация не указана", "No info provided"],
  "Davlat bayrog‘i": ["Флаг страны", "Country flag"],
  "Qaysi davlatdansiz?": ["Из какой вы страны?", "Which country are you from?"],
  "Davlatingizni tanlang": ["Выберите вашу страну", "Choose your country"],
  "Davlatni tanlang": ["Выберите страну", "Choose country"],
  "Davlat tanlanmagan": ["Страна не выбрана", "Country not selected"],
  "Keyinroq profilingizdan o‘zgartira olasiz": ["Позже можно изменить в профиле", "You can change it later in your profile"],
  "Davlat bayrog‘ini tanlang": ["Выберите флаг страны", "Choose a country flag"],
  "Davlatni qidirish": ["Поиск страны", "Search country"],
  "Rasm qo‘yish uchun bosing": ["Нажмите, чтобы добавить фото", "Tap to add a photo"],
  "Rasmni olib tashlash": ["Убрать фото", "Remove photo"],
  "Rasm juda katta": ["Фото слишком большое", "The image is too large"],
  "Rasmni yuklab bo‘lmadi": ["Не удалось загрузить фото", "Couldn’t load the image"],
  "Ko‘rinishi": ["Предпросмотр", "Preview"],
  "Clan qidirish": ["Поиск клана", "Search clans"],
  "Top clanlar": ["Топ кланов", "Top clans"],
  "Qidiruv natijalari": ["Результаты поиска", "Search results"],
  "Clan topilmadi": ["Клан не найден", "Clan not found"],
  "Hozircha clanlar yo‘q": ["Пока нет кланов", "No clans yet"],
  "A‘zolar": ["Участники", "Members"],
  "Jami reyting": ["Общий рейтинг", "Total rating"],
  "Rahbar": ["Глава", "Leader"],
  "Rahbar qilish": ["Сделать главой", "Make leader"],
  "Clandan chiqish": ["Выйти из клана", "Leave clan"],
  "Clandan chiqasizmi?": ["Выйти из клана?", "Leave the clan?"],
  "Clanni tarqatish": ["Распустить клан", "Disband clan"],
  "Clan tarqatilsinmi? Barcha a‘zolar clandan chiqariladi.": ["Распустить клан? Все участники будут исключены.", "Disband the clan? All members will be removed."],
  "Tarqatish": ["Распустить", "Disband"],
  "Tahrirlash": ["Редактировать", "Edit"],
  "Chiqarib yuborish": ["Исключить", "Remove"],
  "Chiqarish": ["Исключить", "Remove"],
  "Yaratish": ["Создать", "Create"],
  "Clanga qo‘shildingiz!": ["Вы вступили в клан!", "You joined the clan!"],
  "Clandan chiqdingiz": ["Вы вышли из клана", "You left the clan"],
  "Rahbarlik topshirildi": ["Руководство передано", "Leadership transferred"],
  "A‘zo clandan chiqarildi": ["Участник исключён из клана", "Member removed from the clan"],
  "Clan to‘lgan (40/40)": ["Клан заполнен (40/40)", "Clan is full (40/40)"],
  "Siz allaqachon clandasiz": ["Вы уже состоите в клане", "You are already in a clan"],
  "Siz boshqa clandasiz. Qo‘shilish uchun avval undan chiqing": ["Вы в другом клане. Сначала выйдите из него", "You are in another clan. Leave it first"],
  "Bu nomdagi clan mavjud": ["Клан с таким названием уже есть", "A clan with this name already exists"],
  "Clan nomi kamida 3 ta belgidan iborat bo‘lsin": ["Название клана — не менее 3 символов", "Clan name must be at least 3 characters"],
  "Clan nomi 20 tadan oshmasin": ["Название клана — не более 20 символов", "Clan name must be 20 characters or fewer"],
  "Faqat rahbar chiqara oladi": ["Исключать может только глава", "Only the leader can remove members"],
  "Faqat rahbar topshira oladi": ["Передать руководство может только глава", "Only the leader can transfer leadership"],
  "O‘zingizni chiqara olmaysiz": ["Нельзя исключить себя", "You can’t remove yourself"],
  "Bu foydalanuvchi clanda emas": ["Этот пользователь не в клане", "This user is not in the clan"],
  "Avval tizimga kiring": ["Сначала войдите в аккаунт", "Please sign in first"],
  "Chiqsangiz, rahbarlik eng eski a‘zoga o‘tadi": ["Если вы выйдете, руководство перейдёт самому старому участнику", "If you leave, leadership passes to the oldest member"],
  "Chiqsangiz, clan o‘chiriladi": ["Если вы выйдете, клан будет удалён", "If you leave, the clan will be deleted"],
  "Bitta clanga eng ko‘pi bilan 40 ta o‘yinchi kira oladi": ["В один клан может вступить не более 40 игроков", "A clan can have up to 40 players"],
  "Clanga qo‘shiling yoki o‘zingizniki yarating": ["Вступите в клан или создайте свой", "Join a clan or create your own"],
  "{} ga rahbarlik topshirilsinmi?": ["Передать руководство игроку {1}?", "Transfer leadership to {1}?"],
  "{} clandan chiqarilsinmi?": ["Исключить {1} из клана?", "Remove {1} from the clan?"],
  "{} / 40 a‘zo": ["{1} / 40 участников", "{1} / 40 members"]
};
