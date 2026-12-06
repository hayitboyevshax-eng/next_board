import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../game/games.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'billiard_screen.dart';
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

  static const _billiardTags = [
    ['Reytingli', '9 shar'],
    ['Kompyuter', '2 kishi'],
    ['Internetsiz', '9 shar'],
  ];

  void _setMode(int i) => setState(() => mode = i);

  void _open() {
    // Billiard: offline rejimi o'z ekranida (kompyuter / ikki kishi), online va hotspot — umumiy ekranlar orqali
    if (game == 'billiard' && mode == 1) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const BilliardScreen()));
      return;
    }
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
    if (id == 'billiard') {
      final bd = size * .5;
      return SizedBox(
        width: size,
        height: size,
        child: Stack(children: [
          Positioned(left: 0, top: size * .12, child: _dot(const Color(0xFFD7263D), bd)),
          Positioned(right: 0, top: 0, child: _dot(const Color(0xFFF6C318), bd)),
          Positioned(left: size * .26, bottom: 0, child: _dot(const Color(0xFFF5F5F0), bd)),
        ]),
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
                onTap: () => _setMode(i),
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
          color: C.ink.withOpacity(.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
        ),
        child: Text(t, style: TextStyle(fontSize: 11.5, color: C.ink, fontWeight: FontWeight.w600)),
      );

  Widget _gameCard(GameInfo g, double h) {
    final on = game == g.id;
    final compact = h < 125; // 3 ta karta bitta ekranga sig'ishi uchun ixcham ko'rinish
    final circle = compact ? 32.0 : 46.0;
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
          Positioned(right: compact ? 18 : 20, top: compact ? 12 : 18, child: _art(g.id, h * (compact ? .40 : .46))),
          Positioned(
            left: 20,
            bottom: compact ? 12 : 18,
            right: compact ? 64 : 80,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(g.name, style: TextStyle(fontSize: compact ? 21 : 26, fontWeight: FontWeight.w800)),
              if (!compact) ...[
                const SizedBox(height: 2),
                Text(g.sub, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: C.muted, fontSize: 13)),
              ],
              SizedBox(height: compact ? 6 : 10),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final t in (g.id == 'billiard' ? _billiardTags[mode] : _tags[mode])) _tag(t)]),
            ]),
          ),
          Positioned(
            right: compact ? 14 : 16,
            bottom: compact ? 12 : 16,
            child: Container(
              width: circle,
              height: circle,
              decoration: BoxDecoration(
                color: on ? C.ink : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: on ? C.ink : C.line, width: 1.5),
              ),
              child: on ? Icon(Icons.check_rounded, color: C.bg) : null,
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
                        style: TextStyle(color: C.muted, fontSize: 13)),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                // shaxmat, shashka va billiard — uchalasi bitta ekranda (aylantirishsiz)
                const gap = 12.0;
                final n = kAllGames.length;
                final h = ((c.maxHeight - gap * (n - 1) - 8) / n).clamp(100.0, 200.0);
                return ListView(
                  padding: const EdgeInsets.only(bottom: 8),
                  children: [
                    for (int i = 0; i < n; i++) ...[
                      if (i > 0) const SizedBox(height: gap),
                      _gameCard(kAllGames[i], h),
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
                      style: TextStyle(color: C.bg, fontSize: 18, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
