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
  String game = kGames.first.id; // tanlangan o'yin (kirish faqat "O'ynash" tugmasi bilan)

  static const _modes = [
    ('Online', Icons.public_rounded, 'Boshqa o‘yinchilar bilan, reytingli o‘yin'),
    ('Offline', Icons.smart_toy_outlined, 'Kompyuterga qarshi yoki ikki kishi bitta telefonda'),
    ('Hotspot', Icons.wifi_tethering_rounded, 'Bitta hotspot orqali ikki telefon, internetsiz'),
  ];

  static const _tags = [
    ['Reytingli', '5 daqiqa'],
    ['3 daraja', '2 kishi'],
    ['Internetsiz', 'Chat'],
  ];

  void _open() {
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
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 5))],
        ),
      );

  Widget _art(String id, double size) {
    if (id == 'chess') {
      return SizedBox(
        width: size,
        height: size,
        child: FittedBox(
          child: Text('♞︎', style: TextStyle(fontSize: 100, height: 1, color: C.ink, shadows: [
            Shadow(color: Colors.black54, blurRadius: 12),
          ])),
        ),
      );
    }
    final d = size * .62;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        Positioned(left: 0, bottom: 0, child: _dot(const Color(0xFF3A3A3F), d, border: Colors.white24)),
        Positioned(right: 0, top: 0, child: _dot(C.ink, d)),
      ]),
    );
  }

  Widget _modeBar() => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
        ),
        child: Row(children: [
          for (int i = 0; i < _modes.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => mode = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  height: 46,
                  decoration: BoxDecoration(
                    color: mode == i ? C.ink : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(_modes[i].$2, size: 18, color: mode == i ? C.bg : C.muted),
                    const SizedBox(width: 6),
                    Text(_modes[i].$1,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: mode == i ? C.bg : C.muted)),
                  ]),
                ),
              ),
            ),
        ]),
      );

  Widget _tag(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
        ),
        child: Text(t, style: const TextStyle(fontSize: 11.5, color: C.ink, fontWeight: FontWeight.w600)),
      );

  Widget _gameCard(GameInfo g, double h) {
    final on = game == g.id;
    return GestureDetector(
      onTap: () => setState(() => game = g.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: h,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: on ? C.ink : C.line, width: on ? 2 : 1),
          gradient: LinearGradient(
            colors: [C.card2, C.card],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Stack(children: [
          Positioned(right: 20, top: 18, child: _art(g.id, h * .46)),
          Positioned(
            left: 20,
            bottom: 18,
            right: 80,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(g.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(g.sub, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: C.muted, fontSize: 13)),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final t in _tags[mode]) _tag(t)]),
            ]),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: on ? C.ink : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: on ? C.ink : C.line, width: 1.5),
              ),
              child: on ? const Icon(Icons.check_rounded, color: C.bg) : null,
            ),
          ),
        ]),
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
            const TopBar('O‘yin tanlang'),
            const SizedBox(height: 4),
            _modeBar(),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Padding(
                key: ValueKey(mode),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(children: [
                  Icon(_modes[mode].$2, size: 16, color: C.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_modes[mode].$3,
                        style: const TextStyle(color: C.muted, fontSize: 13)),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                final h = ((c.maxHeight - 14) / 2).clamp(150.0, 240.0);
                return ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    for (int i = 0; i < kGames.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      _gameCard(kGames[i], h),
                    ],
                  ],
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16, top: 4),
              child: GestureDetector(
                onTap: _open,
                child: Container(
                  height: 60,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: C.ink,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text('${gameName(game)} \u2014 O\u2018ynash',
                      style: const TextStyle(color: C.bg, fontSize: 18, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
