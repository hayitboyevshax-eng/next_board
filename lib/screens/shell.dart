import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../theme.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../services/shop_service.dart';
import '../services/user_service.dart';
import '../services/clan_service.dart';
import '../services/notifier.dart';
import 'friends_screen.dart';
import 'home_screen.dart';
import 'leaderboard_screen.dart';
import 'profile_screen.dart';
import 'shop_screen.dart';

class Shell extends StatefulWidget {
  const Shell();
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int idx = 0;
  // Tab faqat birinchi ochilganda quriladi va keyin keshda turadi (setState uni qayta qurmaydi)
  final List<Widget?> _tabs = List<Widget?>.filled(5, null);
  StreamSubscription? _userSub;
  Timer? _seasonTimer;
  int _seasonSeen = UserService.season;
  void go(int i) {
    if (i == idx) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => idx = i);
  }

  Widget _tab(int i) {
    return _tabs[i] ??= RepaintBoundary(
      child: switch (i) {
        0 => HomeScreen(onTab: go),
        1 => LeaderboardScreen(onBack: () => go(0)),
        2 => const FriendsScreen(),
        3 => const ShopScreen(),
        _ => ProfileScreen(),
      },
    );
  }

  @override
  void initState() {
    super.initState();
    Notifier.instance.start();
    final u = AuthService.user;
    if (u != null) {
      _userSub = UserService.watch(u.uid).listen(ShopService.sync, onError: (_) {});
      ClanService.start();
      _checkSeason();
      _seasonTimer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (UserService.season != _seasonSeen) {
          _seasonSeen = UserService.season;
          _checkSeason();
        }
      });
    }
  }

  /// Yangi mavsum boshlangan bo'lsa maydonlarni 1200 ga qaytaradi va mukofotni beradi
  Future<void> _checkSeason() async {
    final u = AuthService.user;
    if (u == null) return;
    try {
      final r = await UserService.ensureSeason(u.uid);
      if (r != null && mounted) _showSeason(r);
    } catch (_) {}
  }

  void _showSeason(SeasonResult r) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('${r.season + 1}-mavsum yakunlandi'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Siz ${r.rank}-o\u2018rinni egalladingiz (reyting ${r.rating}).'),
          if (r.coins > 0) ...[
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.monetization_on_rounded, color: C.gold),
              const SizedBox(width: 6),
              Text('Mukofot: +${r.coins} tanga', style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ],
          const SizedBox(height: 12),
          Text('Yangi mavsum boshlandi \u2014 reyting 1200 ga qaytdi.',
              style: TextStyle(color: C.muted, fontSize: 13)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Zo\u2018r!'))],
      ),
    );
  }

  @override
  void dispose() {
    _userSub?.cancel();
    _seasonTimer?.cancel();
    ClanService.stop();
    Notifier.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: idx == 0,
      onPopInvoked: (didPop) { if (!didPop) go(0); },
      child: Scaffold(
        body: IndexedStack(index: idx, children: [
          for (int i = 0; i < 5; i++)
            (i == idx || _tabs[i] != null) ? _tab(i) : const SizedBox.shrink(),
        ]),
        bottomNavigationBar: RepaintBoundary(child: _Nav(idx: idx, onTap: go)),
      ),
    );
  }
}

class _Nav extends StatelessWidget {
  final int idx;
  final ValueChanged<int> onTap;
  const _Nav({required this.idx, required this.onTap});
  @override
  Widget build(BuildContext context) {
    Widget item(int i, IconData ic, String t, {int badge = 0}) {
      final on = idx == i;
      final icon = Icon(ic, size: 22, color: on ? C.onInk : C.muted);
      return Expanded(
        child: InkWell(
          onTap: () => onTap(i),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: on ? C.ink : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: badge > 0 ? Badge(label: Text('$badge'), child: icon) : icon,
            ),
            const SizedBox(height: 3),
            Text(t, style: TextStyle(fontSize: 11, color: on ? C.ink : C.muted)),
          ]),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: C.card,
        border: Border(top: BorderSide(color: C.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: StreamBuilder<int>(
            stream: FriendsService.requestCount(),
            builder: (context, snap) => Row(children: [
              item(0, Icons.home_rounded, 'Bosh'),
              item(1, Icons.emoji_events_rounded, 'Reyting'),
              item(2, Icons.group_rounded, 'Do\u2018stlar', badge: snap.data ?? 0),
              item(3, Icons.storefront_rounded, 'Do\u2018kon'),
              item(4, Icons.person_rounded, 'Profil'),
            ]),
          ),
        ),
      ),
    );
  }
}
