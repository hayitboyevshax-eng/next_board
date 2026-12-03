import 'package:flutter/material.dart' hide Text;

/// Daraja (Rank). Yulduzlar (⭐) soniga qarab beriladi — yulduzlar hech qachon sarflanmaydi
/// va mavsum tugaganda ham nolga tushmaydi, shuning uchun daraja doimiy yutuq.
class Rank {
  final int n; // 1..15
  final String name, perk;
  final int stars; // shu darajaga kerakli yulduzlar
  final int coins; // darajaga yetganda beriladigan bir martalik tanga mukofoti
  final Color c1, c2; // emblema gradienti
  final IconData icon;
  const Rank(this.n, this.name, this.stars, this.coins, this.c1, this.c2, this.icon, this.perk);
}

class RankService {
  static const all = <Rank>[
    Rank(1, 'Piyoda', 0, 0, Color(0xFFB4BDCB), Color(0xFF6B7585), Icons.flag_rounded,
        'Yo‘lingiz boshlandi: dastlabki emblema'),
    Rank(2, 'Shogird', 15, 25, Color(0xFF9BE08F), Color(0xFF3E8E41), Icons.eco_rounded,
        'Yashil emblema + 25 tanga'),
    Rank(3, 'Havaskor', 45, 30, Color(0xFF58DAD2), Color(0xFF1E8A87), Icons.explore_rounded,
        'Firuza emblema + 30 tanga'),
    Rank(4, 'Bronza', 100, 40, Color(0xFFF0B27A), Color(0xFF9A5B2C), Icons.shield_rounded,
        'Ichki hoshiyali emblema + 40 tanga'),
    Rank(5, 'Kumush', 180, 50, Color(0xFFF1F4F9), Color(0xFF8C97A6), Icons.shield_rounded,
        'Yaltiroq kumush emblema + 50 tanga'),
    Rank(6, 'Oltin', 300, 75, Color(0xFFFFE9A0), Color(0xFFD59A1A), Icons.military_tech_rounded,
        'Oltin emblema + 75 tanga'),
    Rank(7, 'Platina', 460, 100, Color(0xFFB8F4FF), Color(0xFF3AA6C9), Icons.diamond_rounded,
        'Qanotli emblema + 100 tanga'),
    Rank(8, 'Zumrad', 680, 125, Color(0xFF7BF5BC), Color(0xFF0F9B63), Icons.diamond_rounded,
        'Zumrad qanotli emblema + 125 tanga'),
    Rank(9, 'Yoqut', 960, 150, Color(0xFFFF9A9A), Color(0xFFC0273A), Icons.local_fire_department_rounded,
        'Yoqut qanotli emblema + 150 tanga'),
    Rank(10, 'Safir', 1300, 200, Color(0xFF9CC0FF), Color(0xFF2447C8), Icons.bolt_rounded,
        'Nur taratadigan (pulsatsiya) emblema + 200 tanga'),
    Rank(11, 'Ametist', 1700, 250, Color(0xFFE0B8FF), Color(0xFF7A32C9), Icons.auto_awesome_rounded,
        'Aylanuvchi uchqunlar + 250 tanga'),
    Rank(12, 'Ustoz', 2200, 300, Color(0xFFFFD08A), Color(0xFFE8541E), Icons.whatshot_rounded,
        'Alanga belgili emblema, nur va uchqunlar + 300 tanga'),
    Rank(13, 'Grossmeyster', 2800, 400, Color(0xFFFFB8EA), Color(0xFFC21E8A), Icons.psychology_rounded,
        'Toj taqilgan emblema + 400 tanga'),
    Rank(14, 'Chempion', 3400, 500, Color(0xFFFFEFB0), Color(0xFFB8860B), Icons.emoji_events_rounded,
        'Oltin tojli chempion emblemasi + 500 tanga'),
    Rank(15, 'Afsona', 4000, 1000, Color(0xFFFFF3C2), Color(0xFFFF8A00), Icons.workspace_premium_rounded,
        'Kamalak aylanuvchi hoshiya, toj, qanot va nur + 1000 tanga'),
  ];

  static Rank of(num stars) {
    var r = all.first;
    for (final x in all) {
      if (stars >= x.stars) r = x;
    }
    return r;
  }

  static Rank? next(Rank r) => r.n >= all.length ? null : all[r.n];

  /// Joriy darajadan keyingisiga o'tish: 0..1 (oxirgi darajada 1).
  static double progress(num stars) {
    final r = of(stars);
    final nx = next(r);
    if (nx == null) return 1.0;
    return ((stars - r.stars) / (nx.stars - r.stars)).clamp(0.0, 1.0).toDouble();
  }

  /// Oxirgi 5 daraja (11..15) — Free Fire kabi 3 yulduzli: har bir darajada 3 ta yulduz
  /// to'planadi, 3-yulduzda keyingi darajaga o'tiladi.
  static const tierFrom = 11;
  static const tierStars = 3;
  static bool hasTiers(Rank r) => r.n >= tierFrom;

  /// Daraja ichida nechta yulduz yig'ilgani: 0..3 (3 — faqat oxirgi darajada ko'rinadi,
  /// boshqa darajalarda 3-yulduz yig'ilishi bilan keyingi darajaga o'tiladi).
  static int tiers(num stars) {
    final r = of(stars);
    if (!hasTiers(r)) return 0;
    final nx = next(r);
    final span = nx == null ? 600 : (nx.stars - r.stars);
    final step = span / tierStars;
    return ((stars - r.stars) / step).floor().clamp(0, tierStars).toInt();
  }

  /// Hujjatdan yulduzlar soni.
  static int starsOf(Map<String, dynamic>? d) => ((d?['stars'] ?? 0) as num).toInt();
}
