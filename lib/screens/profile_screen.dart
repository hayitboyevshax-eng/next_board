import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter/widgets.dart' as w show Text;
import '../data/countries.dart';
import '../i18n.dart';
import '../game/games.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../services/shop_service.dart';
import '../services/rank_service.dart';
import '../widgets/rank_widgets.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/clan_widgets.dart';
import '../widgets/uid_label.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'clan_screen.dart' show pickCountry;

class ProfileScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final u = AuthService.user;
    if (u == null) return const SizedBox();
    return SafeArea(
      child: StreamBuilder<Map<String, dynamic>?>(
        stream: UserService.watch(u.uid),
        builder: (context, snap) {
          final d = snap.data ?? {};
          final name = (d['name'] ?? u.displayName ?? 'Player') as String;
          Widget stat(IconData ic, Color col, String v, String l) => Expanded(
                child: Column(children: [
                  Icon(ic, color: col, size: 28),
                  const SizedBox(height: 4),
                  Text(v, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(l, style: TextStyle(color: C.muted, fontSize: 12)),
                ]),
              );
          Widget reward(IconData ic, Color col, String v, String l) => Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: C.card2, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
                  child: Column(children: [
                    Icon(ic, color: col, size: 28),
                    const SizedBox(height: 4),
                    Text(v, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(l, style: TextStyle(color: C.muted, fontSize: 11)),
                  ]),
                ),
              );
          Widget tile(IconData ic, String t, VoidCallback tap) => ListTile(
                leading: Icon(ic),
                title: Text(t),
                trailing: Icon(Icons.chevron_right_rounded, color: C.muted),
                onTap: tap,
              );
          return ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
              ),
            ),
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
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (AuthService.isGoogle) const SizedBox(width: 32), // simmetriya uchun
                Flexible(child: Text('@${d['username']}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 24))),
                if (AuthService.isGoogle)
                  IconButton(
                    icon: Icon(Icons.edit_outlined, size: 16, color: C.muted),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () => editUsername(context, u.uid, '${d['username']}'),
                  ),
              ]),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const SizedBox(width: 32),
              if (countryOf(d['country'] as String?) != null) ...[
                w.Text(flagOf(d['country'] as String?), style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 6),
                Flexible(child: Text(countryName(d['country'] as String?),
                    overflow: TextOverflow.ellipsis, style: TextStyle(color: C.soft))),
              ] else
                Flexible(child: Text('Davlat tanlanmagan', style: TextStyle(color: C.muted))),
              IconButton(
                icon: Icon(Icons.edit_outlined, size: 16, color: C.muted),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () async {
                  final c = await pickCountry(context,
                      selected: d['country'] as String?, title: 'Qaysi davlatdansiz?');
                  if (c != null) await UserService.setCountry(u.uid, c);
                },
              ),
            ]),
            const SizedBox(height: 6),
            Center(child: UidLabel(d['pid'], admin: d['admin'] == true, guest: u.isAnonymous)),
            if (d['clanId'] is String && (d['clanId'] as String).isNotEmpty) ...[
              const SizedBox(height: 8),
              Center(child: ClanTag(d['clanId'], maxNameWidth: 160)),
            ],
            const SizedBox(height: 16),
            RankCard(RankService.starsOf(d)),
            const SizedBox(height: 14),
            ClanEntryCard(clanId: d['clanId']),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(children: [
                stat(Icons.emoji_events_rounded, C.gold, '${d[UserService.totalKey()] ?? 1200}', 'Reyting'),
                stat(Icons.workspace_premium_rounded, C.green, '${d['wins'] ?? 0}', 'G\u2018alaba'),
                stat(Icons.sports_esports_rounded, const Color(0xFFA78BFA), '${d['losses'] ?? 0}', 'Mag\u2018lubiyat'),
              ]),
            ),
            const SizedBox(height: 18),
            const Text('Mukofotlar', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(children: [
              reward(Icons.monetization_on_rounded, C.gold, '${d['coins'] ?? 0}', 'Tangalar'),
              const SizedBox(width: 8),
              reward(Icons.star_rounded, const Color(0xFFA78BFA), '${d['stars'] ?? 0}', 'Yulduzlar'),
              const SizedBox(width: 8),
              reward(Icons.sports_score_rounded, C.ink, '${d['games'] ?? 0}', 'O\u2018yinlar'),
              const SizedBox(width: 8),
              reward(Icons.handshake_rounded, const Color(0xFF60A5FA), '${d['draws'] ?? 0}', 'Durang'),
            ]),
            const SizedBox(height: 14),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                tile(Icons.history_rounded, 'O\u2018yin tarixi', () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const HistoryScreen()))),
                Divider(height: 1, color: C.line),
                tile(Icons.bar_chart_rounded, 'Statistika', () => _stats(context, d)),
                Divider(height: 1, color: C.line),
                tile(Icons.settings_outlined, 'Sozlamalar', () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
              ]),
            ),
            const SizedBox(height: 20),
          ]);
        },
      ),
    );
  }

  void _stats(BuildContext context, Map<String, dynamic> d) {
    final games = (d['games'] ?? 0) as int, wins = (d['wins'] ?? 0) as int;
    final rate = games == 0 ? 0 : (wins * 100 / games).round();
    Widget row(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(a, style: TextStyle(color: C.muted))),
            Text(b, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        );
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Statistika', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            row('Jami o\u2018yinlar', '$games'),
            row('G\u2018alabalar', '$wins'),
            row('Mag\u2018lubiyatlar', '${d['losses'] ?? 0}'),
            row('Duranglar', '${d['draws'] ?? 0}'),
            row('G\u2018alaba foizi', '$rate%'),
            for (final g in kGames) row('${g.name} reytingi', '${d[UserService.ratingKey(g.id)] ?? 1200}'),
          ])),
        ),
      ),
    );
  }
}

/// Username'ni o'zgartirish (faqat Google orqali kirgan akkauntlar uchun)
Future<void> editUsername(BuildContext context, String uid, String current) async {
  final ctrl = TextEditingController(text: current);
  String? err;
  bool busy = false;
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('Username o\u2018zgartirish'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: ctrl,
            maxLength: 20,
            autofocus: true,
            autocorrect: false,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9_.]'))],
            decoration: InputDecoration(prefixText: '@', errorText: err == null ? null : tr(err!)),
          ),
          const SizedBox(height: 4),
          Text('Faqat a\u2013z, 0\u20139, _ va nuqta. 3\u201320 ta belgi.',
              style: TextStyle(color: C.muted, fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(c), child: const Text('Bekor')),
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    set(() {
                      busy = true;
                      err = null;
                    });
                    String? e;
                    try {
                      e = await UserService.changeUsername(uid, ctrl.text);
                    } catch (x) {
                      e = AuthService.errorText(x);
                    }
                    if (e == null) {
                      if (c.mounted) Navigator.pop(c);
                    } else {
                      set(() {
                        busy = false;
                        err = e;
                      });
                    }
                  },
            child: const Text('Saqlash'),
          ),
        ],
      ),
    ),
  );
}

Future<void> editName(BuildContext context, String uid, String current) async {
  final ctrl = TextEditingController(text: current);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Ismni o\u2018zgartirish'),
      content: TextField(controller: ctrl, maxLength: 20, autofocus: true),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Saqlash')),
      ],
    ),
  );
  if (ok == true && ctrl.text.trim().length >= 2) {
    await UserService.rename(uid, ctrl.text);
    await AuthService.user?.updateDisplayName(ctrl.text.trim());
  }
}
