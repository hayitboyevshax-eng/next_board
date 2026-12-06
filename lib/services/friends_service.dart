import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'room_service.dart';
import 'user_service.dart';

/// Do'stlar, do'st so'rovlari, do'stlar chati va o'yinga chaqiriqlar.
///
/// Firestore tuzilmasi:
///   users/{uid}/friends/{friendUid}      -> {t}
///   users/{uid}/requests/{fromUid}       -> {name, username, photo, t}
///   chats/{chatId}                       -> {members, last, lastUid, lastName, t}
///   chats/{chatId}/messages/{id}         -> {uid, name, text, t}
///   challenges/{id}                      -> {from, to, game, room, status, ...}
class FriendsService {
  static final _db = FirebaseFirestore.instance;
  static String get uid => FirebaseAuth.instance.currentUser!.uid;

  static DocumentReference<Map<String, dynamic>> _u(String id) => _db.collection('users').doc(id);
  static CollectionReference<Map<String, dynamic>> _friends(String id) => _u(id).collection('friends');
  static CollectionReference<Map<String, dynamic>> _reqs(String id) => _u(id).collection('requests');
  static CollectionReference<Map<String, dynamic>> get _challenges => _db.collection('challenges');

  static int get _now => DateTime.now().millisecondsSinceEpoch;

  static String chatId(String a, String b) => a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

  static Future<Map<String, dynamic>> _me() async =>
      (await UserService.ref(uid).get()).data() ?? {};

  // ---------- do'stlar ----------
  static Stream<List<String>> friendIds() =>
      _friends(uid).snapshots().map((s) => s.docs.map((d) => d.id).toList());

  static Stream<List<Map<String, dynamic>>> requests() => _reqs(uid).snapshots().map((s) {
        final l = s.docs.map((d) => <String, dynamic>{...d.data(), 'uid': d.id}).toList();
        l.sort((a, b) => ((b['t'] ?? 0) as int).compareTo((a['t'] ?? 0) as int));
        return l;
      });

  static Stream<int> requestCount() => _reqs(uid).snapshots().map((s) => s.docs.length);

  /// Username (@ bilan yoki @siz) yoki UID bo'yicha qidirish
  static Future<Map<String, dynamic>?> find(String q) async {
    q = q.trim().toLowerCase();
    if (q.startsWith('@')) q = q.substring(1);
    q = q.replaceAll('#', '');
    if (q.isEmpty) return null;
    var s = await _db.collection('users').where('username', isEqualTo: q).limit(1).get();
    if (s.docs.isEmpty) {
      final n = int.tryParse(q);
      if (n != null) {
        s = await _db.collection('users').where('pid', isEqualTo: n).limit(1).get();
      }
    }
    if (s.docs.isEmpty) return null;
    return <String, dynamic>{...s.docs.first.data(), 'uid': s.docs.first.id};
  }

  /// Xabar matnini qaytaradi, xatoda String throw qiladi
  static Future<String> sendRequest(Map<String, dynamic> target) async {
    final tid = target['uid'] as String;
    if (tid == uid) throw 'Bu o\u2018zingizning akkauntingiz';
    if ((await _friends(uid).doc(tid).get()).exists) throw 'Allaqachon do\u2018stsiz';
    if ((await _reqs(uid).doc(tid).get()).exists) {
      await accept(tid);
      return 'Endi do\u2018stsiz!';
    }
    if ((await _reqs(tid).doc(uid).get()).exists) throw 'So\u2018rov allaqachon yuborilgan';
    final me = await _me();
    await _reqs(tid).doc(uid).set({
      'name': me['name'] ?? 'Player',
      'username': me['username'] ?? '',
      'photo': me['photo'],
      't': _now,
    });
    return 'So\u2018rov yuborildi';
  }

  static Future<void> accept(String fromUid) async {
    final b = _db.batch();
    b.set(_friends(uid).doc(fromUid), {'t': _now});
    b.set(_friends(fromUid).doc(uid), {'t': _now});
    b.delete(_reqs(uid).doc(fromUid));
    await b.commit();
  }

  static Future<void> decline(String fromUid) => _reqs(uid).doc(fromUid).delete();

  static Future<void> remove(String friendUid) async {
    final b = _db.batch();
    b.delete(_friends(uid).doc(friendUid));
    b.delete(_friends(friendUid).doc(uid));
    await b.commit();
  }

  // ---------- chat ----------
  static Stream<QuerySnapshot<Map<String, dynamic>>> messages(String friendUid) => _db
      .collection('chats')
      .doc(chatId(uid, friendUid))
      .collection('messages')
      .orderBy('t')
      .limitToLast(150)
      .snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> myChats() =>
      _db.collection('chats').where('members', arrayContains: uid).snapshots();

  static Future<void> say(String friendUid, String name, String text) async {
    final id = chatId(uid, friendUid);
    final t = _now;
    final b = _db.batch();
    b.set(_db.collection('chats').doc(id).collection('messages').doc(),
        {'uid': uid, 'name': name, 'text': text, 't': t});
    b.set(_db.collection('chats').doc(id), {
      'members': [uid, friendUid],
      'last': text,
      'lastUid': uid,
      'lastName': name,
      't': t,
    });
    await b.commit();
  }

  // ---------- chaqiriqlar ----------
  /// (challengeId, roomCode)
  static Future<(String, String)> sendChallenge(String toUid, String game) async {
    final me = await _me();
    final room = await RoomService.create(game);
    final ref = _challenges.doc();
    await ref.set({
      'from': uid,
      'fromName': me['name'] ?? 'Player',
      'fromUsername': me['username'] ?? '',
      'fromPhoto': me['photo'],
      'fromRating': me[UserService.ratingKey(game)] ?? 1200,
      'to': toUid,
      'game': game,
      'room': room,
      'status': 'pending',
      't': _now,
    });
    return (ref.id, room);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> incomingChallenges() =>
      _challenges.where('to', isEqualTo: uid).where('status', isEqualTo: 'pending').snapshots();

  static Stream<DocumentSnapshot<Map<String, dynamic>>> challenge(String id) =>
      _challenges.doc(id).snapshots();

  static Future<Map<String, dynamic>?> challengeOnce(String id) async {
    final s = await _challenges.doc(id).get();
    final d = s.data();
    return d == null ? null : <String, dynamic>{...d, 'id': s.id};
  }

  /// Qabul qilish: xonaga qo'shiladi va o'yin turini qaytaradi
  static Future<String> acceptChallenge(Map<String, dynamic> c) async {
    final game = await RoomService.join(c['room'] as String);
    try {
      await _challenges.doc(c['id'] as String).update({'status': 'accepted'});
    } catch (_) {}
    return game;
  }

  static Future<void> declineChallenge(String id) async {
    try {
      await _challenges.doc(id).update({'status': 'declined'});
    } catch (_) {}
  }

  static Future<void> cancelChallenge(String id) async {
    try {
      final s = await _challenges.doc(id).get();
      if (s.data()?['status'] == 'pending') {
        await _challenges.doc(id).update({'status': 'cancelled'});
      }
    } catch (_) {}
  }
}
