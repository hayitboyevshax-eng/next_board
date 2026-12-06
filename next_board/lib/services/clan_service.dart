import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'auth_service.dart';
import 'user_service.dart';

/// Clan yaratish natijasi: xato matni yoki yangi clan id'si.
class ClanResult {
  final String? error, id;
  const ClanResult.err(this.error) : id = null;
  const ClanResult.ok(this.id) : error = null;
}

class _Lite {
  final DateTime t = DateTime.now();
  Map<String, dynamic>? data;
  late Future<Map<String, dynamic>?> future;
}

/// Clanlar.
///
/// Firestore tuzilmasi (Firebase Storage ham, Blaze tarif ham KERAK EMAS):
///   clans/{id}        -> {name, nameLower, about, flag, owner, members:[uid...], count,
///                         emblem (0..11, ilovadagi tayyor emblema), created}
///   users/{uid}.clanId -> a'zo bo'lgan clan id'si (reyting/do'stlar ro'yxatida nom ko'rsatish uchun)
///   users/{uid}.clanTag -> a'zoning shaxsiy TAG'i (1–12 belgi, faqat clanda bo'lganda)
///
/// Bitta clanda ko'pi bilan [maxMembers] a'zo. Chegara Firestore qoidalarida ham tekshiriladi.
class ClanService {
  static const int maxMembers = 40;
  static const int emblemCount = 12; // ClanEmblems.all bilan bir xil bo'lsin
  static int _emb(int e) => (e < 0 || e >= emblemCount) ? 0 : e;
  static final _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get col => _db.collection('clans');
  static DocumentReference<Map<String, dynamic>> ref(String id) => col.doc(id);
  static DocumentReference<Map<String, dynamic>> _photoRef(String id) =>
      _db.collection('clanPhotos').doc(id);
  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  static const int tagMin = 1;
  static const int tagMax = 12;
  static final RegExp _tagRe = RegExp(r'^[\p{L}\p{N}][\p{L}\p{N} ._\-!]*$', unicode: true);

  // ------------------------------------------------------------------ holat
  /// Joriy foydalanuvchining clan id'si (yo'q bo'lsa null). Shell ishga tushiradi.
  static final ValueNotifier<String?> mine = ValueNotifier<String?>(null);

  /// Clan ma'lumoti o'zgarganda (nom, bayroq, rasm) belgilarni yangilash uchun
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  static StreamSubscription? _uSub, _cSub;
  static String? _watching;

  static void start() {
    stop();
    final uid = _uid;
    if (uid == null) return;
    _uSub = UserService.watch(uid).listen((d) {
      final c = d?['clanId'];
      final id = (c is String && c.isNotEmpty) ? c : null;
      if (mine.value != id) mine.value = id;
      if (id == _watching) return;
      _cSub?.cancel();
      _cSub = null;
      _watching = id;
      if (id == null) return;
      // Clan o'chirilgan yoki a'zolikdan chiqarilgan bo'lsa — o'z hujjatimizdagi clanId'ni tozalaymiz
      _cSub = ref(id).snapshots().listen((s) {
        if (s.metadata.isFromCache) return;
        final m = s.data()?['members'];
        if (!s.exists || m is! List || !m.contains(uid)) _clearMine(uid);
      }, onError: (_) {});
    }, onError: (_) {});
  }

  static void stop() {
    _uSub?.cancel();
    _cSub?.cancel();
    _uSub = null;
    _cSub = null;
    _watching = null;
    mine.value = null;
  }

  static Future<void> _clearMine(String uid) async {
    try {
      await UserService.ref(uid).update({'clanId': FieldValue.delete(), 'clanTag': FieldValue.delete()});
    } catch (_) {}
  }

  /// Eskirgan clanId'ni (clan o'chirilgan / chiqarib yuborilgan) tozalaydi
  static Future<void> verify() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final u = await UserService.ref(uid).get();
      final cid = u.data()?['clanId'];
      if (cid is! String || cid.isEmpty) return;
      final c = await ref(cid).get(const GetOptions(source: Source.server));
      final m = c.data()?['members'];
      if (!c.exists || m is! List || !m.contains(uid)) await _clearMine(uid);
    } catch (_) {}
  }

  static Future<String?> _guard(Future<String?> Function() f) async {
    try {
      return await f();
    } catch (e) {
      return e is String ? e : AuthService.errorText(e);
    }
  }

  // ------------------------------------------------------------- tekshiruv
  static String? validName(String n) {
    final s = n.trim();
    if (s.length < 3) return 'Clan nomi kamida 3 ta belgidan iborat bo‘lsin';
    if (s.length > 20) return 'Clan nomi 20 tadan oshmasin';
    return null;
  }

  /// TAG: 1–12 belgi (harf, raqam, bo'sh joy va . _ - !). Bo'sh qoldirilsa — null (TAG o'chiriladi).
  static String? validTag(String t) {
    final s = t.trim();
    if (s.isEmpty) return null;
    if (s.length < tagMin || s.length > tagMax) return 'TAG $tagMin–$tagMax ta belgidan iborat bo‘lsin';
    if (!_tagRe.hasMatch(s)) return 'TAG da faqat harf, raqam va . _ - ! belgilari bo‘lsin';
    return null;
  }

  /// O'z TAG'ini qo'yish (bo'sh matn — olib tashlash). Faqat clanda bo'lganda.
  static Future<String?> setTag(String tag) => _guard(() async {
        final uid = _uid;
        if (uid == null) return 'Avval tizimga kiring';
        if (mine.value == null) return 'TAG qo‘yish uchun avval clanga qo‘shiling';
        final err = validTag(tag);
        if (err != null) return err;
        final t = tag.trim().replaceAll(RegExp(r' +'), ' ');
        await UserService.ref(uid)
            .update({'clanTag': t.isEmpty ? FieldValue.delete() : t});
        return null;
      });

  // -------------------------------------------------------------- o'qish
  static Map<String, dynamic> _m(DocumentSnapshot<Map<String, dynamic>> s) =>
      <String, dynamic>{...?s.data(), 'id': s.id};

  static List<Map<String, dynamic>> _list(QuerySnapshot<Map<String, dynamic>> s) =>
      s.docs.map(_m).toList();

  static Stream<Map<String, dynamic>?> watch(String id) =>
      ref(id).snapshots().map((s) => s.exists ? _m(s) : null);

  /// Eng ko'p a'zoli clanlar
  static Stream<List<Map<String, dynamic>>> top() =>
      col.orderBy('count', descending: true).limit(50).snapshots().map(_list);

  /// Nom boshlanishi bo'yicha qidirish
  static Future<List<Map<String, dynamic>>> search(String q) async {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return [];
    final r = await col
        .where('nameLower', isGreaterThanOrEqualTo: s)
        .where('nameLower', isLessThan: '$s\uf8ff')
        .limit(30)
        .get();
    return _list(r);
  }

  /// Clan a'zolari (foydalanuvchi hujjatlari, 'uid' bilan)
  static Stream<List<Map<String, dynamic>>> membersOf(String id) => _db
      .collection('users')
      .where('clanId', isEqualTo: id)
      .snapshots()
      .map((s) => s.docs.map((d) => <String, dynamic>{...d.data(), 'uid': d.id}).toList());

  // --------------------------------------------- qisqa ma'lumot keshi (belgi uchun)
  static final Map<String, _Lite> _liteCache = {};

  static Map<String, dynamic>? liteSync(String id) => _liteCache[id]?.data;

  static Future<Map<String, dynamic>?> lite(String id) {
    final c = _liteCache[id];
    if (c != null && DateTime.now().difference(c.t) < const Duration(minutes: 3)) {
      return c.future;
    }
    final e = _Lite();
    if (c != null) e.data = c.data; // yangilanguncha eski qiymat ko'rinib turadi
    if (_liteCache.length > 300) _liteCache.clear();
    _liteCache[id] = e;
    e.future = _fetchLite(id, e);
    return e.future;
  }

  static Future<Map<String, dynamic>?> _fetchLite(String id, _Lite e) async {
    try {
      final s = await ref(id).get();
      final m = s.exists ? _m(s) : null;
      e.data = m;
      return m;
    } catch (_) {
      _liteCache.remove(id);
      return e.data;
    }
  }

  static void invalidate(String id) {
    _liteCache.remove(id);
    tick.value++;
  }

  // -------------------------------------------------------------- yozish
  static Future<ClanResult> create({
    required String name,
    required String about,
    required String flag,
    int emblem = 0,
  }) async {
    try {
      final uid = _uid;
      if (uid == null) return const ClanResult.err('Avval tizimga kiring');
      final err = validName(name);
      if (err != null) return ClanResult.err(err);
      if (flag.isEmpty) return const ClanResult.err('Davlat bayrog‘ini tanlang');
      await verify();
      final me = await UserService.ref(uid).get();
      final cur = me.data()?['clanId'];
      if (cur is String && cur.isNotEmpty) return const ClanResult.err('Siz allaqachon clandasiz');
      final nm = name.trim();
      final lower = nm.toLowerCase();
      final dup = await col.where('nameLower', isEqualTo: lower).limit(1).get();
      if (dup.docs.isNotEmpty) return const ClanResult.err('Bu nomdagi clan mavjud');
      final id = col.doc().id;
      final b = _db.batch();
      b.set(ref(id), {
        'name': nm,
        'nameLower': lower,
        'about': about.trim(),
        'flag': flag,
        'owner': uid,
        'members': [uid],
        'count': 1,
        'emblem': _emb(emblem),
        'created': FieldValue.serverTimestamp(),
      });
      b.update(UserService.ref(uid), {'clanId': id, 'clanTag': FieldValue.delete()});
      await b.commit();
      return ClanResult.ok(id);
    } catch (e) {
      return ClanResult.err(e is String ? e : AuthService.errorText(e));
    }
  }

  /// Nom, ma'lumot, bayroqni o'zgartirish (faqat rahbar)
  static Future<String?> edit(String id,
          {required String name, required String about, required String flag, int emblem = 0}) =>
      _guard(() async {
        final err = validName(name);
        if (err != null) return err;
        if (flag.isEmpty) return 'Davlat bayrog‘ini tanlang';
        final nm = name.trim();
        final lower = nm.toLowerCase();
        final dup = await col.where('nameLower', isEqualTo: lower).limit(2).get();
        if (dup.docs.any((d) => d.id != id)) return 'Bu nomdagi clan mavjud';
        await ref(id).update({
          'name': nm,
          'nameLower': lower,
          'about': about.trim(),
          'flag': flag,
          'emblem': _emb(emblem),
        });
        invalidate(id);
        return null;
      });

  static Future<String?> join(String id) => _guard(() async {
        final uid = _uid;
        if (uid == null) return 'Avval tizimga kiring';
        await verify();
        return await _db.runTransaction<String?>((tx) async {
          final cs = await tx.get(ref(id));
          final d = cs.data();
          if (d == null) return 'Clan topilmadi';
          final us = await tx.get(UserService.ref(uid));
          final cur = us.data()?['clanId'];
          if (cur is String && cur.isNotEmpty) return 'Siz allaqachon clandasiz';
          final members = List<String>.from((d['members'] as List?) ?? const []);
          if (members.contains(uid)) {
            tx.update(UserService.ref(uid), {'clanId': id, 'clanTag': FieldValue.delete()});
            return null;
          }
          if (members.length >= maxMembers) return 'Clan to‘lgan (40/40)';
          members.add(uid);
          tx.update(ref(id), {'members': members, 'count': members.length});
          tx.update(UserService.ref(uid), {'clanId': id, 'clanTag': FieldValue.delete()});
          return null;
        });
      });

  /// Clandan chiqish. Rahbar chiqsa, rahbarlik eng eski a'zoga o'tadi; oxirgi a'zo chiqsa clan o'chadi.
  static Future<String?> leave(String id) => _guard(() async {
        final uid = _uid;
        if (uid == null) return 'Avval tizimga kiring';
        return await _db.runTransaction<String?>((tx) async {
          final cs = await tx.get(ref(id));
          final d = cs.data();
          if (d == null) {
            tx.update(UserService.ref(uid), {'clanId': FieldValue.delete(), 'clanTag': FieldValue.delete()});
            return null;
          }
          final members = List<String>.from((d['members'] as List?) ?? const []);
          members.remove(uid);
          if (members.isEmpty) {
            tx.delete(ref(id));
            tx.delete(_photoRef(id));
          } else {
            final upd = <String, dynamic>{'members': members, 'count': members.length};
            if (d['owner'] == uid) upd['owner'] = members.first;
            tx.update(ref(id), upd);
          }
          tx.update(UserService.ref(uid), {'clanId': FieldValue.delete(), 'clanTag': FieldValue.delete()});
          return null;
        });
      });

  /// A'zoni chiqarib yuborish (faqat rahbar)
  static Future<String?> kick(String id, String target) => _guard(() async {
        final uid = _uid;
        if (uid == null) return 'Avval tizimga kiring';
        if (target == uid) return 'O‘zingizni chiqara olmaysiz';
        return await _db.runTransaction<String?>((tx) async {
          final d = (await tx.get(ref(id))).data();
          if (d == null) return 'Clan topilmadi';
          if (d['owner'] != uid) return 'Faqat rahbar chiqara oladi';
          final members = List<String>.from((d['members'] as List?) ?? const []);
          if (!members.remove(target)) return null;
          tx.update(ref(id), {'members': members, 'count': members.length});
          return null;
        });
      });

  /// Rahbarlikni boshqa a'zoga topshirish (faqat rahbar)
  static Future<String?> transfer(String id, String target) => _guard(() async {
        final uid = _uid;
        if (uid == null) return 'Avval tizimga kiring';
        return await _db.runTransaction<String?>((tx) async {
          final d = (await tx.get(ref(id))).data();
          if (d == null) return 'Clan topilmadi';
          if (d['owner'] != uid) return 'Faqat rahbar topshira oladi';
          final members = List<String>.from((d['members'] as List?) ?? const []);
          if (!members.contains(target)) return 'Bu foydalanuvchi clanda emas';
          tx.update(ref(id), {'owner': target});
          return null;
        });
      });

  /// Clanni tarqatish (faqat rahbar). Qolgan a'zolarning clanId'si ilova ochilganda avtomatik tozalanadi.
  static Future<String?> disband(String id) => _guard(() async {
        final uid = _uid;
        if (uid == null) return 'Avval tizimga kiring';
        final b = _db.batch();
        b.delete(ref(id));
        b.delete(_photoRef(id));
        b.update(UserService.ref(uid), {'clanId': FieldValue.delete(), 'clanTag': FieldValue.delete()});
        await b.commit();
        invalidate(id);
        return null;
      });
}
