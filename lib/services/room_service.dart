import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'user_service.dart';

class RoomService {
  static final _col = FirebaseFirestore.instance.collection('rooms');
  static String get uid => FirebaseAuth.instance.currentUser!.uid;

  static String _code() {
    const c = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random();
    return List.generate(6, (_) => c[r.nextInt(c.length)]).join();
  }

  /// Foydalanuvchi ma'lumoti: avval mahalliy keshdan (darhol), bo'lmasa serverdan (4 soniyagacha).
  /// Aloqa sust bo'lganda Firestore get() ~10 soniya osilib qolmasligi uchun.
  static Future<Map<String, dynamic>> _userData() async {
    final ref = UserService.ref(uid);
    Map<String, dynamic>? d;
    try {
      d = (await ref.get(const GetOptions(source: Source.cache))).data();
    } catch (_) {}
    if (d == null || d.isEmpty) {
      try {
        d = (await ref.get().timeout(const Duration(seconds: 4))).data();
      } catch (_) {}
    }
    return d ?? {};
  }

  static Map<String, dynamic> _pick(Map<String, dynamic> d, String game) => {
        'name': d['name'] ?? FirebaseAuth.instance.currentUser?.displayName ?? 'Player',
        'rating': d[UserService.ratingKey(game)] ?? 1200,
      };

  static Future<Map<String, dynamic>> _me(String game) async => _pick(await _userData(), game);

  static Future<String> create(String game, {bool public = false}) async {
    final me = await _me(game);
    String code = _code();
    for (int i = 0; i < 3; i++) {
      bool taken = false;
      try {
        taken = (await _col.doc(code).get().timeout(const Duration(seconds: 3))).exists;
      } catch (_) {}
      if (!taken) break;
      code = _code();
    }
    await _col.doc(code).set({
      'game': game,
      'status': 'waiting',
      'public': public,
      'wUid': uid,
      'wName': me['name'],
      'wRating': me['rating'],
      'bUid': null,
      'bName': null,
      'bRating': null,
      'moves': <String>[],
      'winner': null,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    return code;
  }

  /// Xonaga qo'shilish. O'yin turini qaytaradi.
  static Future<String> join(String code) async {
    code = code.trim().toUpperCase();
    final ref = _col.doc(code);
    final u = await _userData(); // tranzaksiyadan oldin — ichida tarmoq kutilmasin
    return FirebaseFirestore.instance.runTransaction<String>((tx) async {
      final s = await tx.get(ref);
      if (!s.exists) throw 'Xona topilmadi';
      final d = s.data()!;
      if (d['wUid'] == uid) throw 'Bu sizning xonangiz';
      if (d['status'] != 'waiting') throw 'Xona band yoki yopilgan';
      final me = _pick(u, d['game'] as String);
      tx.update(ref, {
        'bUid': uid,
        'bName': me['name'],
        'bRating': me['rating'],
        'status': 'playing',
      });
      return d['game'] as String;
    });
  }

  /// Tezkor o'yin: (kod, qo'shildimi)
  static Future<(String, bool)> quick(String game) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final q = await _col
        .where('status', isEqualTo: 'waiting')
        .where('public', isEqualTo: true)
        .where('game', isEqualTo: game)
        .limit(10)
        .get();
    for (final d in q.docs) {
      final data = d.data();
      if (data['wUid'] == uid) continue;
      if (now - (data['created'] as int) > 120000) continue;
      try {
        await join(d.id);
        return (d.id, true);
      } catch (_) {}
    }
    final code = await create(game, public: true);
    return (code, false);
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> watch(String code) =>
      _col.doc(code).snapshots();

  static Future<void> sendMove(String code, int index, String enc) async {
    final ref = _col.doc(code);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final s = await tx.get(ref);
      final moves = List<String>.from(s.data()?['moves'] ?? []);
      if (moves.length != index) return;
      moves.add(enc);
      tx.update(ref, {'moves': moves});
    });
  }

  /// Billiard uchun: tartib raqamisiz hodisa qo'shadi (ikkala o'yinchi ham yozishi mumkin).
  /// arrayUnion serverda ketma-ket qo'shadi va internet sust bo'lsa navbatda turadi.
  static Future<void> pushEvent(String code, String enc) async {
    try {
      await _col.doc(code).update({'moves': FieldValue.arrayUnion([enc])});
    } catch (_) {}
  }

  /// O'yinni tugatadi. Tranzaksiya (internet yo'q) bajarilmasa oddiy update'ga o'tadi —
  /// u navbatda turib, aloqa tiklanganda raqibga yetib boradi.
  static Future<void> finish(String code, String winner, String reason) async {
    final ref = _col.doc(code);
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final s = await tx.get(ref);
        if (!s.exists || s.data()?['status'] == 'finished') return;
        tx.update(ref, {'status': 'finished', 'winner': winner, 'reason': reason});
      });
    } catch (_) {
      try {
        await ref.update({'status': 'finished', 'winner': winner, 'reason': reason});
      } catch (_) {}
    }
  }

  /// "Men tirikman" belgisi (billiard): raqib shu orqali aloqa uzilganini biladi.
  static Future<void> heartbeat(String code, int side) async {
    try {
      await _col.doc(code).update({'hb$side': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  static Future<void> cancel(String code) async {
    try {
      final s = await _col.doc(code).get();
      if (s.exists && s.data()?['status'] == 'waiting') await _col.doc(code).delete();
    } catch (_) {}
  }

  static Future<int> onlineCount() async {
    try {
      final c = await _col.where('status', isEqualTo: 'playing').count().get();
      return (c.count ?? 0) * 2;
    } catch (_) {
      return 0;
    }
  }

  // chat
  static Stream<QuerySnapshot<Map<String, dynamic>>> chat(String code) =>
      _col.doc(code).collection('chat').orderBy('t').limit(100).snapshots();

  static Future<void> say(String code, String name, String text) =>
      _col.doc(code).collection('chat').add({
        'uid': uid,
        'name': name,
        'text': text,
        't': DateTime.now().millisecondsSinceEpoch,
      });
}
