import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w show Text;
import '../data/countries.dart';
import '../i18n.dart';
import '../game/games.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../services/shop_service.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../services/rank_service.dart';
import '../widgets/rank_widgets.dart';
import '../widgets/common.dart';
import '../widgets/uid_label.dart';
import '../widgets/clan_widgets.dart';

/// Istalgan o'yinchining ommaviy profili: ID, reyting, statistika.
class PlayerProfileScreen extends StatefulWidget {
  final String uid;
  const PlayerProfileScreen({required this.uid});
  @override
  State<PlayerProfileScreen> createState() => _PlayerProfileScreenState();
}

class _PlayerProfileScreenState extends State<PlayerProfileScreen> {
  bool busy = false;
  bool get mine => AuthService.user?.uid == widget.uid;

  Future<int?> _rank(int rating) async {
    try {
      final c = await FirebaseFirestore.instance
          .collection('users')
          .where(UserService.totalKey(), isGreaterThan: rating)
          .count()
          .get();
      return (c.count ?? 0) + 1;
    } catch (_) {
      return null;
    }
  }

  Future<void> _add(Map<String, dynamic> d) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final msg = await FriendsService.sendRequest({...d, 'uid': widget.uid});
      if (mounted) toast(context, msg);
    } catch (e) {
      if (mounted) toast(context, e is String ? e : AuthService.errorText(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Widget _stat(IconData ic, Color col, String v, String l) => Expanded(
        child: Column(children: [
          Icon(ic, color: col, size: 26),
          const SizedBox(height: 4),
          Text(v, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(l, style: TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Expanded(child: Text(a, style: TextStyle(color: C.muted))),
          Text(b, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<Map<String, dynamic>?>(
          stream: UserService.watch(widget.uid),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
              return Center(child: CircularProgressIndicator(color: C.ink));
            }
            final d = snap.data;
            if (d == null) {
              return Column(children: [
                TopBar('Profil'),
                Expanded(child: Center(child: Text('Foydalanuvchi topilmadi', style: TextStyle(color: C.muted)))),
              ]);
            }
            final name = (d['name'] ?? 'Player') as String;
            final games = ((d['games'] ?? 0) as num).toInt();
            final wins = ((d['wins'] ?? 0) as num).toInt();
            final rate = games == 0 ? 0 : (wins * 100 / games).round();
            final rating = ((d[UserService.totalKey()] ?? 1200) as num).toInt();
            return Column(children: [
              const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: TopBar('Profil')),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
                  Center(
                    child: SizedBox(
                      width: 104,
                      height: 104,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Avatar(name, photo: d['photo'], size: 104, frame: d['frame']),
                        Positioned(
                          right: -10,
                          bottom: -8,
                          child: RankBadge(RankService.of(RankService.starsOf(d)), size: 50, animated: false),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (d['username'] != null)
                    Center(
                      child: Text('@${d['username']}',
                          style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 24)),
                    ),
                  if (countryOf(d['country'] as String?) != null)
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      w.Text(flagOf(d['country'] as String?), style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Flexible(child: Text(countryName(d['country'] as String?),
                          overflow: TextOverflow.ellipsis, style: TextStyle(color: C.soft))),
                    ]),
                  const SizedBox(height: 6),
                  Center(child: UidLabel(d['pid'], admin: d['admin'] == true)),
                  if (d['clanId'] is String && (d['clanId'] as String).isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Center(child: ClanTag(d['clanId'], maxNameWidth: 160)),
                  ],
                  const SizedBox(height: 10),
                  Center(child: RankChip(RankService.of(RankService.starsOf(d)), height: 30)),
                  const SizedBox(height: 16),
                  AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(children: [
                      _stat(Icons.emoji_events_rounded, C.gold, '$rating', 'Reyting'),
                      _stat(Icons.workspace_premium_rounded, C.green, '$wins', 'G‘alaba'),
                      _stat(Icons.sports_esports_rounded, const Color(0xFFA78BFA),
                          '${d['losses'] ?? 0}', 'Mag‘lubiyat'),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(children: [
                      FutureBuilder<int?>(
                        key: ValueKey(rating),
                        future: _rank(rating),
                        builder: (c, s) => _row('Mavsumdagi o‘rni', s.data == null ? '—' : '${s.data}-o‘rin'),
                      ),
                      _row('Jami o‘yinlar', '$games'),
                      _row('Duranglar', '${d['draws'] ?? 0}'),
                      _row('G‘alaba foizi', '$rate%'),
                      for (final g in kGames)
                        _row('${g.name} reytingi', '${d[UserService.ratingKey(g.id)] ?? 1200}'),
                    ]),
                  ),
                  if (!mine) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: busy ? null : () => _add(d),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: C.ink,
                          foregroundColor: C.bg,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: const Text('Do‘st qo‘shish',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ),
                    ),
                  ],
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// Qulay ochish: Navigator orqali o'yinchi profiliga o'tish
void openPlayer(BuildContext context, String? uid) {
  if (uid == null || uid.isEmpty) return;
  Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerProfileScreen(uid: uid)));
}
