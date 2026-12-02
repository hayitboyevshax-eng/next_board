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

  Widget _mini(String id) {
    switch (id) {
      case 'chess':
        return const Center(
            child: Text('\u265E\uFE0E', style: TextStyle(fontSize: 80, color: C.ink)));
      case 'checkers':
        return Stack(alignment: Alignment.center, children: [
          Transform.translate(offset: const Offset(-16, 12), child: _dot(const Color(0xFF3A3A3F), 52, border: Colors.white24)),
          Transform.translate(offset: const Offset(16, -10), child: _dot(Colors.white, 52)),
        ]);
      default:
        return FittedBox(child: _art(id));
    }
  }

  Widget _gameTile(GameInfo g) => GestureDetector(
        onTap: () => _open(g.id),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: C.line),
            gradient: const LinearGradient(
                colors: [Color(0xFF26262A), Color(0xFF111113)],
                begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Align(alignment: Alignment.centerRight, child: SizedBox(width: 96, height: 96, child: _mini(g.id)))),
            Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(g.sub, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: C.muted, fontSize: 13)),
          ]),
        ),
      );

  Widget _modeChip(int i, String t, String s, IconData ic) {
    final on = mode == i;
    final fg = on ? Colors.black : Colors.white;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => mode = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: on ? C.ink : C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? C.ink : C.line),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 22, color: fg),
            const SizedBox(height: 4),
            Text(t, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: fg)),
            Text(s, style: TextStyle(fontSize: 10.5, color: on ? Colors.black54 : C.muted)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const TopBar('O\u2018yin tanlang'),
            const SizedBox(height: 4),
            Row(children: [
              _modeChip(0, 'Online', 'Boshqalar bilan', Icons.public_rounded),
              const SizedBox(width: 8),
              _modeChip(1, 'Offline', 'Kompyuterga qarshi', Icons.smart_toy_outlined),
              const SizedBox(width: 8),
              _modeChip(2, 'Hotspot', 'Internetsiz', Icons.wifi_tethering_rounded),
            ]),
            const SizedBox(height: 16),
            Expanded(
              child: Column(children: [
                for (int i = 0; i < kGames.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Expanded(child: _gameTile(kGames[i])),
                ],
                const SizedBox(height: 12),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
