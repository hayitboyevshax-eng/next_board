import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../game/games.dart';
import 'auth_service.dart';
import 'rank_service.dart';

class Reward {
  final int coins, stars, delta, newRating;
  final int newStars; // yig'ilgan jami yulduzlar (daraja progressi uchun)
  final Rank? rankUp; // yangi darajaga chiqqan bo'lsa shu daraja
  final int rankBonus; // daraja uchun berilgan tanga
  const Reward(this.coins, this.stars, this.delta, this.newRating,
      {this.newStars = 0, this.rankUp, this.rankBonus = 0});
}

/// Mavsum yakunlanganda beriladigan mukofot natijasi
class SeasonResult {
  final int season, rank, rating, coins;
  const SeasonResult(this.season, this.rank, this.rating, this.coins);
}

class UserService {
  static final _db = FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> ref(String uid) =>
      _db.collection('users').doc(uid);

  // ---- Mavsumlar: har 14 kunda reyting 1200 ga qaytadi ----
  // Mavsum raqami vaqtdan hisoblanadi (barcha qurilmalarda bir xil), reyting maydonlari
  // mavsumga bog'langan: chessRating_s0, chessRating_s1 ... Yangi mavsumda maydon yo'q => 1200.
  static final DateTime seasonEpoch = DateTime.utc(2026, 12, 2, 19); // 2026-12-03 00:00 (Toshkent)
  static const int seasonDays = 14;

  static int seasonAt(DateTime t) {
    final ms = t.toUtc().difference(seasonEpoch).inMilliseconds;
    if (ms < 0) return 0;
    return ms ~/ const Duration(days: seasonDays).inMilliseconds;
  }

  static int get season => seasonAt(DateTime.now());

  static Duration get seasonLeft {
    final end = seasonEpoch.add(Duration(days: seasonDays * (season + 1)));
    return end.difference(DateTime.now().toUtc());
  }

  static String seasonLeftText() {
    final d = seasonLeft;
    if (d.inHours >= 24) return '${d.inDays} kun ${d.inHours % 24} soat';
    if (d.inMinutes >= 60) return '${d.inHours} soat ${d.inMinutes % 60} daqiqa';
    return '${d.inMinutes < 1 ? 1 : d.inMinutes} daqiqa';
  }

  static String ratingKey(String game, [int? s]) => '${game}Rating_s${s ?? season}';
  static String totalKey([int? s]) => 'rating_s${s ?? season}';

  static int _prize(int rank) {
    if (rank == 1) return 300;
    if (rank == 2) return 200;
    if (rank == 3) return 150;
    if (rank <= 10) return 75;
    if (rank <= 50) return 25;
    return 0;
  }

  /// Joriy mavsum maydonlarini 1200 bilan yaratadi. O'tgan mavsum tugagan bo'lsa,
  /// o'rniga qarab tanga mukofotini beradi va natijani qaytaradi (bir marta).
  static Future<SeasonResult?> ensureSeason(String uid) async {
    final r = ref(uid);
    final s = await r.get();
    final d = s.data();
    if (d == null) return null;
    final cur = season;
    final upd = <String, dynamic>{};
    if (d[totalKey()] == null) upd[totalKey()] = 1200;
    for (final g in kGames) {
      final k = ratingKey(g.id);
      if (d[k] == null) upd[k] = 1200;
    }
    SeasonResult? res;
    bool retryLater = false;
    final last = (d['season'] as num?)?.toInt();
    if (last != null && last < cur) {
      final myPrev = (d[totalKey(last)] as num?)?.toInt();
      final claimed = (d['seasonClaimed'] as num?)?.toInt();
      if (myPrev != null && myPrev != 1200 && claimed != last) {
        try {
          final c = await _db
              .collection('users')
              .where(totalKey(last), isGreaterThan: myPrev)
              .count()
              .get();
          final rank = (c.count ?? 0) + 1;
          final coins = _prize(rank);
          if (coins > 0) upd['coins'] = FieldValue.increment(coins);
          upd['seasonClaimed'] = last;
          res = SeasonResult(last, rank, myPrev, coins);
        } catch (_) {
          retryLater = true; // internet yo'q — keyingi safar qayta uriniladi
        }
      }
    }
    if (last != cur && !retryLater) upd['season'] = cur;
    if (upd.isNotEmpty) await r.update(upd);
    return res;
  }

  // ---- UID: faqat raqamdan iborat 6 xonali, takrorlanmas son (100000..999999) ----
  static bool isPid(dynamic v) => v is int && v >= 100000 && v <= 999999;

  static Future<int> _newPid() async {
    final rnd = Random();
    for (var i = 0; i < 12; i++) {
      final n = 100000 + rnd.nextInt(900000);
      final s = await _db.collection('users').where('pid', isEqualTo: n).limit(1).get();
      if (s.docs.isEmpty) return n;
    }
    return 100000 + rnd.nextInt(900000);
  }

  static final _numericRe = RegExp(r'^\d+$');
  static final _idLikeRe = RegExp(r'^id\d+$');

  /// Username'ni o'zgartiradi. Muvaffaqiyatli bo'lsa null, aks holda xato matnini qaytaradi.
  static Future<String?> changeUsername(String uid, String raw) async {
    var un = raw.trim().toLowerCase();
    if (un.startsWith('@')) un = un.substring(1);
    if (!AuthService.usernameRe.hasMatch(un)) {
      return 'Username 3\u201320 ta belgi: a\u2013z, 0\u20139, _ va nuqta';
    }
    // faqat raqamli username UID bilan qidiruvda adashtiradi
    if (_numericRe.hasMatch(un)) return 'Username faqat raqamlardan iborat bo\u2018lmasin';
    final me = (await ref(uid).get()).data() ?? {};
    if (me['username'] == un) return null;
    // "id123456" ko'rinishi tizim uchun band (faqat o'zining UID'siga mos kelsa mumkin)
    if (_idLikeRe.hasMatch(un) && un != 'id${me['pid']}') {
      return 'Bu username band, boshqasini tanlang';
    }
    final q = await _db.collection('users').where('username', isEqualTo: un).limit(2).get();
    if (q.docs.any((d) => d.id != uid)) return 'Bu username band, boshqasini tanlang';
    await ref(uid).update({'username': un});
    return null;
  }

  /// Admin uchun chiroyli UID va "admin" belgisi (faqat admin akkaunt kirganda o'rnatiladi)
  static const adminPid = 777777;
  static Future<void> ensureAdmin(User u) async {
    if (!AuthService.isAdmin) return;
    try {
      final r = ref(u.uid);
      final d = (await r.get()).data() ?? {};
      final upd = <String, dynamic>{};
      if (d['admin'] != true) upd['admin'] = true;
      if (d['pid'] != adminPid) {
        final q = await _db.collection('users').where('pid', isEqualTo: adminPid).limit(1).get();
        if (q.docs.isEmpty || q.docs.first.id == u.uid) upd['pid'] = adminPid;
      }
      if (upd.isNotEmpty) await r.update(upd);
    } catch (_) {}
  }

  /// Foydalanuvchi davlati (ISO kod, masalan 'UZ')
  static Future<void> setCountry(String uid, String code) => ref(uid).update({'country': code});

  static Future<void> ensure(User u, {String? name, String? country}) async {
    final r = ref(u.uid);
    final s = await r.get();
    if (s.exists) {
      final data = s.data() ?? {};
      final upd = <String, dynamic>{};
      if (u.photoURL != null && data['photo'] != u.photoURL) upd['photo'] = u.photoURL;
      final oldPid = data['pid'];
      int pid;
      if (isPid(oldPid)) {
        pid = oldPid as int;
      } else {
        // eski 5 xonali (yoki yo'q) ID -> yangi 6 xonali UID
        pid = await _newPid();
        upd['pid'] = pid;
      }
      final un = data['username'];
      if (un == null) {
        upd['username'] = AuthService.usernameOf(u) ?? 'id$pid';
      } else if (!isPid(oldPid) && oldPid != null && un == 'id$oldPid' && AuthService.usernameOf(u) == null) {
        upd['username'] = 'id$pid'; // standart username eski ID'ga bog'langan edi
      }
      if (country != null && (data['country'] ?? '') == '') upd['country'] = country;
      if (upd.isNotEmpty) await r.update(upd);
      return;
    }
    final rnd = Random();
    final pid = await _newPid();
    final nm = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : (u.displayName?.isNotEmpty == true
            ? u.displayName!
            : (u.isAnonymous
                ? 'Mehmon${1000 + rnd.nextInt(9000)}'
                : (AuthService.usernameOf(u) ?? u.email?.split('@').first ?? 'Player')));
    await r.set({
      'name': nm,
      'photo': u.photoURL,
      'pid': pid,
      'username': AuthService.usernameOf(u) ?? 'id$pid',
      if (country != null) 'country': country,
      totalKey(): 1200,
      for (final g in kGames) ratingKey(g.id): 1200,
      'season': season,
      'wins': 0,
      'losses': 0,
      'draws': 0,
      'games': 0,
      'coins': 100,
      'stars': 0,
      'created': FieldValue.serverTimestamp(),
    });
  }

  static Stream<Map<String, dynamic>?> watch(String uid) =>
      ref(uid).snapshots().map((s) => s.data());

  static Future<void> rename(String uid, String name) =>
      ref(uid).update({'name': name.trim()});

  /// result: win | loss | draw
  static Future<Reward> record({
    required String uid,
    required String game,
    required String result,
    required String mode,
    int oppRating = 1200,
    String oppName = '',
    int level = 1, // kompyuter qiyinligi: 0 = eng oson
  }) async {
    final r = ref(uid);
    final snap = await r.get();
    final d = snap.data() ?? {};
    final key = ratingKey(game);
    final my = ((d[key] ?? 1200) as num).toInt();
    int delta = 0, coins = 0, stars = 0;
    if (mode == 'online') {
      final score = result == 'win' ? 1.0 : (result == 'draw' ? 0.5 : 0.0);
      final exp = 1 / (1 + pow(10, (oppRating - my) / 400));
      delta = (24 * (score - exp)).round();
      if (result == 'win' && delta < 5) delta = 5;
      if (result == 'loss' && delta > -5) delta = -5;
      coins = result == 'win' ? 25 : (result == 'draw' ? 10 : 5);
      stars = result == 'win' ? 8 : (result == 'draw' ? 3 : 0);
    } else if (mode == 'ai') {
      coins = result == 'win' ? 10 : (result == 'draw' ? 4 : 1);
      // eng oson darajada (0) faqat g'alaba uchun 1 ⭐; qolgan darajalarda g'alaba uchun 2 ⭐
      stars = result == 'win' ? (level == 0 ? 1 : 2) : 0;
    }
    // ---- Daraja (Rank): yulduzlar bo'yicha. Yangi darajaga chiqsa — bir martalik tanga mukofoti ----
    final oldStars = ((d['stars'] ?? 0) as num).toInt();
    final newStars = oldStars + stars;
    final rankBefore = RankService.of(oldStars);
    final rankAfter = RankService.of(newStars);
    // rankClaimed yo'q (eski o'yinchi) bo'lsa — hozirgi daraja uchun orqaga qarab mukofot berilmaydi
    final claimed = ((d['rankClaimed'] ?? rankBefore.n) as num).toInt();
    int rankBonus = 0;
    Rank? rankUp;
    if (rankAfter.n > claimed) {
      for (int i = claimed; i < rankAfter.n; i++) {
        rankBonus += RankService.all[i].coins;
      }
      rankUp = rankAfter;
    }
    final upd = <String, dynamic>{
      'games': FieldValue.increment(1),
      'coins': FieldValue.increment(coins + rankBonus),
      'stars': FieldValue.increment(stars),
      if (rankAfter.n > claimed) 'rankClaimed': rankAfter.n,
    };
    if (result == 'win') upd['wins'] = FieldValue.increment(1);
    if (result == 'loss') upd['losses'] = FieldValue.increment(1);
    if (result == 'draw') upd['draws'] = FieldValue.increment(1);
    if (delta != 0) {
      upd[key] = my + delta; // yangi o'yinlarda maydon bo'lmasligi mumkin — mutlaq qiymat yoziladi
      upd[totalKey()] = ((d[totalKey()] ?? 1200) as num).toInt() + delta;
    }
    await r.update(upd);
    await r.collection('history').add({
      'game': game,
      'result': result,
      'mode': mode,
      'opp': oppName,
      'delta': delta,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    return Reward(coins, stars, delta, my + delta,
        newStars: newStars, rankUp: rankUp, rankBonus: rankBonus);
  }
}
