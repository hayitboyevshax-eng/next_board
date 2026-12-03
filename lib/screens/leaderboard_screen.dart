import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../game/games.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../services/shop_service.dart';
import '../theme.dart';
import '../services/rank_service.dart';
import '../widgets/rank_widgets.dart';
import '../widgets/common.dart';
import '../widgets/clan_widgets.dart';
import 'player_profile_screen.dart';

class LeaderboardScreen extends StatefulWidget {
  final VoidCallback onBack;
  const LeaderboardScreen({required this.onBack});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  int tab = 0;
  List<String> get keys => [UserService.totalKey(), for (final g in kGames) UserService.ratingKey(g.id)];
  static final names = ['Umumiy', for (final g in kGames) g.name];

  /// Joriy mavsum maydoni bo'yicha saralangan o'yinchilar + hali maydoni yo'q (1200 hisoblanadigan) o'yinchilar
  List<Map<String, dynamic>> _merge(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> a,
      List<QueryDocumentSnapshot<Map<String, dynamic>>> b) {
    final m = <String, Map<String, dynamic>>{};
    for (final d in [...b, ...a]) {
      m[d.id] = {...d.data(), 'uid': d.id};
    }
    final key = keys[tab];
    int val(Map<String, dynamic> x) => ((x[key] ?? 1200) as num).toInt();
    final l = m.values.toList()
      ..sort((p, q) {
        final c = val(q).compareTo(val(p));
        return c != 0 ? c : '${p['name'] ?? ''}'.compareTo('${q['name'] ?? ''}');
      });
    return l.take(50).toList();
  }

  Future<int?> _rank(int myRating) async {
    try {
      final c = await FirebaseFirestore.instance
          .collection('users')
          .where(keys[tab], isGreaterThan: myRating)
          .count()
          .get();
      return (c.count ?? 0) + 1;
    } catch (_) {
      return null;
    }
  }

  Widget _rankBadge(int i) {
    if (i < 3) {
      const cols = [Color(0xFFFFC53D), Color(0xFFC0C0C8), Color(0xFFCD7F32)];
      return Icon(Icons.workspace_premium_rounded, color: cols[i], size: 28);
    }
    return Text('${i + 1}', textAlign: TextAlign.center,
        style: TextStyle(fontSize: 16, color: C.soft, fontWeight: FontWeight.w700));
  }

  @override
  Widget build(BuildContext context) {
    final uid = AuthService.user?.uid;
    return SafeArea(
      child: Column(children: [
        TopBar('Reyting',
            titleIcon: Icon(Icons.emoji_events_rounded, color: C.gold),
            trailing: null),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16)),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (int i = 0; i < names.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => tab = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: tab == i ? C.ink : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(names[i],
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: tab == i ? C.onInk : C.soft)),
                    ),
                  ),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          child: Row(children: [
            Icon(Icons.timer_outlined, size: 16, color: C.gold),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Mavsum tugashiga ${UserService.seasonLeftText()} \u00B7 keyin reyting 1200 ga qaytadi',
                style: TextStyle(color: C.muted, fontSize: 12),
              ),
            ),
          ]),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .orderBy(keys[tab], descending: true)
                .limit(50)
                .snapshots(),
            builder: (context, snap) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('users').limit(100).snapshots(),
              builder: (context, snapAll) {
              if (snap.hasError && snapAll.hasError) {
                return Center(child: Text('Reytingni yuklab bo\u2018lmadi', style: TextStyle(color: C.muted)));
              }
              if (!snap.hasData && !snapAll.hasData) {
                return Center(child: CircularProgressIndicator(color: C.ink));
              }
              final docs = _merge(snap.data?.docs ?? const [], snapAll.data?.docs ?? const []);
              Map<String, dynamic>? mine;
              for (final d in docs) { if (d['uid'] == uid) mine = d; }
              // Ro'yxatda ko'ringan o'rin bilan bir xil bo'lishi uchun (teng reytingda ham)
              final listRank = docs.indexWhere((d) => d['uid'] == uid) + 1;
              return Column(children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (c, i) {
                      final d = docs[i];
                      final me = d['uid'] == uid;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => openPlayer(context, d['uid'] as String?),
                        child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: me ? C.card2 : C.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: me ? C.muted : C.line),
                        ),
                        child: Row(children: [
                          SizedBox(width: 34, child: Center(child: _rankBadge(i))),
                          const SizedBox(width: 8),
                          Avatar(d['name'] ?? '?', photo: d['photo'], size: 40, frame: d['frame']),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Flexible(
                                  child: Text(d['name'] ?? '',
                                      maxLines: 1, overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                          color: ShopService.of('name', d['nameColor'])?.c1 ?? C.ink)),
                                ),
                                if (d['clanId'] is String && (d['clanId'] as String).isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  ClanTag(d['clanId'], tag: d['clanTag'], maxNameWidth: 70),
                                ],
                              ]),
                              Text('@${d['username'] ?? ''} \u00B7 ID #${d['pid'] ?? ''}',
                                  maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: C.muted, fontSize: 11.5)),
                            ]),
                          ),
                          RankBadge(RankService.of(RankService.starsOf(d)), size: 36, animated: false),
                          const SizedBox(width: 10),
                          Text('${d[keys[tab]] ?? 1200}',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        ]),
                        ),
                      );
                    },
                  ),
                ),
                if (uid != null)
                  FutureBuilder<int?>(
                    key: ValueKey('$tab-${mine?[keys[tab]]}'),
                    future: _rank((mine?[keys[tab]] ?? 1200) as int),
                    builder: (c, s) {
                      final r = listRank > 0 ? listRank : s.data;
                      return Container(
                      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: C.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: C.line),
                      ),
                      child: Row(children: [
                        Icon(Icons.bar_chart_rounded, color: C.gold, size: 30),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            r == null ? 'Sizning o\u2018rningiz' : 'Sizning o\u2018rningiz: $r-o\u2018rin',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        StreamBuilder<Map<String, dynamic>?>(
                          stream: UserService.watch(uid),
                          builder: (c, u) => Text('${u.data?[keys[tab]] ?? 1200}',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                        ),
                      ]),
                    );
                    },
                  ),
              ]);
              },
            ),
          ),
        ),
      ]),
    );
  }
}
