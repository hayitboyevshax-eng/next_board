import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_service.dart';

class Reward {
  final int coins, stars, delta, newRating;
  const Reward(this.coins, this.stars, this.delta, this.newRating);
}

class UserService {
  static final _db = FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> ref(String uid) =>
      _db.collection('users').doc(uid);

  static String ratingKey(String game) => '${game}Rating';

  static Future<void> ensure(User u, {String? name}) async {
    final r = ref(u.uid);
    final s = await r.get();
    if (s.exists) {
      final data = s.data() ?? {};
      final upd = <String, dynamic>{};
      if (u.photoURL != null && data['photo'] != u.photoURL) upd['photo'] = u.photoURL;
      if (data['username'] == null) {
        final pid = data['pid'] ?? (10000 + Random().nextInt(90000));
        if (data['pid'] == null) upd['pid'] = pid;
        upd['username'] = AuthService.usernameOf(u) ?? 'id$pid';
      }
      if (upd.isNotEmpty) await r.update(upd);
      return;
    }
    final rnd = Random();
    final pid = 10000 + rnd.nextInt(90000);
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
      'rating': 1200,
      'chessRating': 1200,
      'checkersRating': 1200,
      'giveawayRating': 1200,
      'reversiRating': 1200,
      'connect4Rating': 1200,
      'gomokuRating': 1200,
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
  }) async {
    final r = ref(uid);
    final snap = await r.get();
    final d = snap.data() ?? {};
    final key = ratingKey(game);
    final my = (d[key] ?? 1200) as int;
    int delta = 0, coins = 0, stars = 0;
    if (mode == 'online') {
      final score = result == 'win' ? 1.0 : (result == 'draw' ? 0.5 : 0.0);
      final exp = 1 / (1 + pow(10, (oppRating - my) / 400));
      delta = (24 * (score - exp)).round();
      if (result == 'win' && delta < 5) delta = 5;
      if (result == 'loss' && delta > -5) delta = -5;
      coins = result == 'win' ? 25 : (result == 'draw' ? 10 : 5);
      stars = result == 'win' ? 12 : (result == 'draw' ? 4 : 1);
    } else if (mode == 'ai') {
      coins = result == 'win' ? 10 : (result == 'draw' ? 4 : 1);
      stars = result == 'win' ? 3 : 0;
    }
    final upd = <String, dynamic>{
      'games': FieldValue.increment(1),
      'coins': FieldValue.increment(coins),
      'stars': FieldValue.increment(stars),
    };
    if (result == 'win') upd['wins'] = FieldValue.increment(1);
    if (result == 'loss') upd['losses'] = FieldValue.increment(1);
    if (result == 'draw') upd['draws'] = FieldValue.increment(1);
    if (delta != 0) {
      upd[key] = my + delta; // yangi o'yinlarda maydon bo'lmasligi mumkin — mutlaq qiymat yoziladi
      upd['rating'] = FieldValue.increment(delta);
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
    return Reward(coins, stars, delta, my + delta);
  }
}
