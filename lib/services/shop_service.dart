import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import 'user_service.dart';

/// Do'kon buyumi. Kategoriyalar:
///   pieces — donalar uslubi (c1 = oq tomon rangi, c2 = qora tomon rangi)
///   frame  — profil ramkasi (c1 = ramka rangi, c2 berilsa gradient)
///   name   — ism rangi (c1)
class ShopItem {
  final String id, cat, name;
  final int price;
  final Color? c1, c2;
  const ShopItem(this.id, this.cat, this.name, this.price, [this.c1, this.c2]);
}

/// Foydalanuvchi hujjati:
///   owned -> [itemId, ...]
///   pieces / frame / nameColor -> tanlangan buyum id'lari
class ShopService {
  static const items = <ShopItem>[
    // ---- donalar uslubi ----
    ShopItem('p_classic', 'pieces', 'Klassik', 0),
    ShopItem('p_wood', 'pieces', 'Yog‘och', 150, Color(0xFFF1DDB4), Color(0xFF5B3A21)),
    ShopItem('p_gold', 'pieces', 'Oltin', 250, Color(0xFFF2CF63), Color(0xFF6B4B12)),
    ShopItem('p_ice', 'pieces', 'Muz', 250, Color(0xFFE3F4FF), Color(0xFF35607F)),
    ShopItem('p_neon', 'pieces', 'Neon', 350, Color(0xFF6BF0E8), Color(0xFFE468D6)),
    // ---- profil ramkasi ----
    ShopItem('f_none', 'frame', 'Oddiy', 0),
    ShopItem('f_gold', 'frame', 'Oltin', 150, Color(0xFFE2B454)),
    ShopItem('f_emerald', 'frame', 'Zumrad', 200, Color(0xFF5CC9A0)),
    ShopItem('f_ruby', 'frame', 'Yoqut', 200, Color(0xFFE0645C)),
    ShopItem('f_royal', 'frame', 'Shoh', 350, Color(0xFFE2B454), Color(0xFF8B6BE0)),
    // ---- ism rangi ----
    ShopItem('n_default', 'name', 'Oddiy', 0),
    ShopItem('n_gold', 'name', 'Oltin', 100, Color(0xFFE2B454)),
    ShopItem('n_mint', 'name', 'Yalpiz', 100, Color(0xFF5CC9A0)),
    ShopItem('n_sky', 'name', 'Osmon', 150, Color(0xFF6CB4F0)),
    ShopItem('n_rose', 'name', 'Atirgul', 150, Color(0xFFF08BA0)),
  ];

  static const _field = {'pieces': 'pieces', 'frame': 'frame', 'name': 'nameColor'};
  static const _defaults = {'pieces': 'p_classic', 'frame': 'f_none', 'name': 'n_default'};

  /// Tanlanganlar (Shell foydalanuvchi hujjatini kuzatib yangilab turadi).
  static Map<String, String> equipped = Map.of(_defaults);
  static final ValueNotifier<int> tick = ValueNotifier(0);

  static ShopItem byId(String? id) =>
      items.firstWhere((i) => i.id == id, orElse: () => items.first);

  static ShopItem active(String cat) {
    final id = equipped[cat];
    final it = items.firstWhere((i) => i.id == id && i.cat == cat,
        orElse: () => items.firstWhere((i) => i.id == _defaults[cat]));
    return it;
  }

  /// Boshqa foydalanuvchi hujjatidagi id bo'yicha buyum (yo'q bo'lsa null).
  static ShopItem? of(String cat, Object? id) {
    for (final i in items) {
      if (i.cat == cat && i.id == id && i.c1 != null) return i;
    }
    return null;
  }

  static void sync(Map<String, dynamic>? d) {
    final m = <String, String>{};
    _field.forEach((cat, f) {
      final v = d?[f];
      m[cat] = v is String ? v : _defaults[cat]!;
    });
    equipped = m;
    tick.value++;
  }

  static Set<String> owned(Map<String, dynamic>? d) {
    final o = d?['owned'];
    return {..._defaults.values, if (o is List) ...o.map((e) => '$e')};
  }

  /// Xatoda xabar matnini qaytaradi, muvaffaqiyatda null. Sotib olingach buyum avtomatik tanlanadi.
  static Future<String?> buy(String uid, ShopItem it) {
    final ref = UserService.ref(uid);
    return FirebaseFirestore.instance.runTransaction<String?>((tx) async {
      final s = await tx.get(ref);
      final d = s.data() ?? <String, dynamic>{};
      final coins = (d['coins'] as num?)?.toInt() ?? 0;
      if (owned(d).contains(it.id)) return 'Allaqachon sotib olingan';
      if (coins < it.price) return 'Tangalar yetarli emas';
      tx.update(ref, {
        'coins': coins - it.price,
        'owned': FieldValue.arrayUnion([it.id]),
        _field[it.cat]!: it.id,
      });
      return null;
    });
  }

  static Future<void> equip(String uid, ShopItem it) =>
      UserService.ref(uid).update({_field[it.cat]!: it.id});

  static String equippedIn(Map<String, dynamic>? d, String cat) {
    final v = d?[_field[cat]!];
    return v is String ? v : _defaults[cat]!;
  }
}
