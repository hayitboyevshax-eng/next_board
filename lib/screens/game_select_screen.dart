import 'package:flutter/material.dart';
import '../game/games.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'lan_screen.dart';
import 'offline_screen.dart';
import 'online_screen.dart';

class GameSelectScreen extends StatefulWidget {
  const GameSelectScreen();
  @override
  State<GameSelectScreen> createState() => _GameSelectScreenState();
}

class _GameSelectScreenState extends State<GameSelectScreen> {
  int mode = 0; // 0 online, 1 offline, 2 hotspot (LAN)

  void _open(String game) {
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => mode == 0
            ? OnlineScreen(game: game)
            : (mode == 1 ? OfflineScreen(game: game) : LanScreen(game: game))));
  }

  Widget _gameCard(String title, String sub, String game, Widget art) {
    return GestureDetector(
      onTap: () => _open(game),
      child: Container(
        height: 168,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
          gradient: const LinearGradient(
              colors: [Color(0xFF26262A), Color(0xFF101012)],
              begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(right: -10, top: -10, child: art),
          Positioned(
            left: 18, right: 18, bottom: 16,
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(color: C.muted, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, size: 28),
            ]),
          ),
        ]),
      ),
    );
  }

  static Widget _dot(Color c, double s, {Color? border}) => Container(
        width: s,
        height: s,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
              center: const Alignment(-.3, -.3),
              colors: [Color.lerp(c, Colors.white, .3)!, Color.lerp(c, Colors.black, .2)!]),
          border: border == null ? null : Border.all(color: border, width: 2),
        ),
      );

  Widget _art(String id) {
    switch (id) {
      case 'giveaway':
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Stack(children: [
            Transform.translate(offset: const Offset(-34, 18), child: _dot(const Color(0xFF2A2A2E), 56, border: Colors.white24)),
            Transform.translate(offset: const Offset(0, -2), child: _dot(Colors.white, 56)),
          ]),
        );
      case 'reversi':
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            width: 84,
            height: 84,
            color: const Color(0xFF2E7D4F),
            child: GridView.count(
              crossAxisCount: 2,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(6),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              children: [
                _dot(Colors.white, 30),
                _dot(const Color(0xFF0B0B0C), 30),
                _dot(const Color(0xFF0B0B0C), 30),
                _dot(Colors.white, 30),
              ],
            ),
          ),
        );
      case 'connect4':
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            width: 84,
            height: 84,
            color: const Color(0xFF1E4FD8),
            child: GridView.count(
              crossAxisCount: 3,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(5),
              mainAxisSpacing: 3,
              crossAxisSpacing: 3,
              children: [
                _dot(const Color(0xFF0B2370), 22),
                _dot(const Color(0xFFFFC53D), 22),
                _dot(const Color(0xFF0B2370), 22),
                _dot(const Color(0xFFEF4444), 22),
                _dot(const Color(0xFFFFC53D), 22),
                _dot(const Color(0xFF0B2370), 22),
                _dot(const Color(0xFFFFC53D), 22),
                _dot(const Color(0xFFEF4444), 22),
                _dot(const Color(0xFFEF4444), 22),
              ],
            ),
          ),
        );
      default: // gomoku
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            width: 84,
            height: 84,
            color: const Color(0xFFD9B26F),
            child: Stack(children: [
              Positioned(left: 6, top: 6, child: _dot(const Color(0xFF0B0B0C), 22)),
              Positioned(left: 26, top: 26, child: _dot(const Color(0xFF0B0B0C), 22)),
              Positioned(left: 46, top: 46, child: _dot(const Color(0xFF0B0B0C), 22)),
              Positioned(left: 46, top: 6, child: _dot(Colors.white, 22)),
              Positioned(left: 6, top: 46, child: _dot(Colors.white, 22)),
            ]),
          ),
        );
    }
  }

  Widget _miniCard(GameInfo g) => GestureDetector(
        onTap: () => _open(g.id),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.line),
            gradient: const LinearGradient(
                colors: [Color(0xFF26262A), Color(0xFF101012)],
                begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            Positioned(right: -8, top: -6, child: Opacity(opacity: .95, child: _art(g.id))),
            Positioned(
              left: 14, right: 12, bottom: 12,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(g.sub, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: C.muted, fontSize: 11.5)),
              ]),
            ),
          ]),
        ),
      );

  Widget _mode(String t, String s, IconData ic, bool on, VoidCallback tap) => AppCard(
        onTap: tap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Icon(ic, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(s, style: const TextStyle(color: C.muted, fontSize: 12)),
            ]),
          ),
          Container(
            width: 24, height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: on ? Colors.white : C.muted, width: 2),
            ),
            child: on
                ? Center(child: Container(
                    width: 12, height: 12,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)))
                : null,
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const TopBar('O\u2018yin tanlang'),
            const SizedBox(height: 8),
            _gameCard('Shaxmat', 'Strategiya va aql o\u2018yini', 'chess',
                Text('\u265E\uFE0E', style: TextStyle(fontSize: 150, color: Colors.white.withOpacity(.16)))),
            const SizedBox(height: 14),
            _gameCard('Shashka', 'Oddiy, lekin qiziqarli', 'checkers',
                Padding(
                  padding: const EdgeInsets.only(top: 14, right: 14),
                  child: Stack(children: [
                    for (final e in [
                      [const Offset(0, 40), true],
                      [const Offset(-60, 14), false],
                      [const Offset(-30, -8), true],
                    ])
                      Transform.translate(
                        offset: e[0] as Offset,
                        child: Container(
                          width: 76, height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              center: const Alignment(-.3, -.3),
                              colors: (e[1] as bool)
                                  ? const [Color(0xFFFFFFFF), Color(0xFFBDBDBD)]
                                  : const [Color(0xFF55555A), Color(0xFF101011)],
                            ),
                            border: Border.all(color: Colors.white24, width: 3),
                            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 4))],
                          ),
                        ),
                      ),
                  ]),
                )),
            const SizedBox(height: 22),
            const Text('Boshqa o\u2018yinlar', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
              children: [for (final g in kGames.skip(2)) _miniCard(g)],
            ),
            const SizedBox(height: 24),
            const Text('O\u2018yin rejimi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            _mode('Online', 'Boshqa o\u2018yinchilar bilan', Icons.public_rounded, mode == 0,
                () => setState(() => mode = 0)),
            const SizedBox(height: 10),
            _mode('Offline', 'Kompyuterga qarshi', Icons.sports_esports_outlined, mode == 1,
                () => setState(() => mode = 1)),
            const SizedBox(height: 10),
            _mode('Hotspot', 'Bitta hotspot orqali ikki telefon, internetsiz', Icons.wifi_tethering_rounded, mode == 2,
                () => setState(() => mode = 2)),
            const SizedBox(height: 16),
          ]),
        ),
      ),
    );
  }
}
