import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'offline_screen.dart';
import 'online_screen.dart';

class GameSelectScreen extends StatefulWidget {
  const GameSelectScreen();
  @override
  State<GameSelectScreen> createState() => _GameSelectScreenState();
}

class _GameSelectScreenState extends State<GameSelectScreen> {
  bool online = true;

  void _open(String game) {
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => online ? OnlineScreen(game: game) : OfflineScreen(game: game)));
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
            const SizedBox(height: 24),
            const Text('O\u2018yin rejimi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            _mode('Online', 'Boshqa o\u2018yinchilar bilan', Icons.public_rounded, online,
                () => setState(() => online = true)),
            const SizedBox(height: 10),
            _mode('Offline', 'Kompyuterga qarshi', Icons.sports_esports_outlined, !online,
                () => setState(() => online = false)),
            const SizedBox(height: 16),
          ]),
        ),
      ),
    );
  }
}
