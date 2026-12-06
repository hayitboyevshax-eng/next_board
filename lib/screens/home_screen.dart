import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../services/auth_service.dart';
import '../services/shop_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_select_screen.dart';
import 'clan_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const HomeScreen({required this.onTab});

  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final name = AuthService.user?.displayName;
    final shown = (name == null || name.trim().isEmpty) ? 'o‘yinchi' : name.trim();
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [C.bg2, C.bg],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // --- yuqori qator ---
            Row(children: [
              Crown(size: 28, color: C.gold),
              const SizedBox(width: 8),
              const Text('NEXT BOARD',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const Spacer(),
              IconButton(
                tooltip: 'Clan',
                onPressed: () => openClans(context),
                icon: Icon(Icons.shield_outlined, color: C.gold, size: 26),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () => onTab(4),
                child: ValueListenableBuilder<int>(
                  valueListenable: ShopService.tick,
                  builder: (_, __, ___) => Avatar(shown,
                      photo: AuthService.user?.photoURL,
                      size: 40,
                      frame: ShopService.equipped['frame']),
                ),
              ),
            ]),
            const SizedBox(height: 22),
            ValueListenableBuilder<int>(
              valueListenable: ShopService.tick,
              builder: (_, __, ___) => Text('Salom, $shown',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: ShopService.active('name').c1 ?? C.ink)),
            ),
            const SizedBox(height: 4),
            Text('Bugun qaysi o‘yinni o‘ynaymiz?',
                style: TextStyle(color: C.muted, fontSize: 15)),
            const SizedBox(height: 18),

            // --- hero ---
            Expanded(child: _Hero(onTap: () => push(const GameSelectScreen()))),
            const SizedBox(height: 16),

            // --- asosiy tugma ---
            SizedBox(
              height: 58,
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => push(const GameSelectScreen()),
                style: ElevatedButton.styleFrom(
                  backgroundColor: C.ink,
                  foregroundColor: C.onInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.play_arrow_rounded, size: 30),
                  SizedBox(width: 6),
                  Text('O‘ynash', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
            const SizedBox(height: 12),

            Center(
              child: Text('v$kAppVersion', style: TextStyle(color: C.muted, fontSize: 11)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final VoidCallback onTap;
  const _Hero({required this.onTap});

  Widget _pill(String t, IconData ic) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: C.bg.withOpacity(.55),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ic, size: 14, color: C.gold),
          const SizedBox(width: 5),
          Text(t, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(child: GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: C.line),
          gradient: LinearGradient(
            colors: [C.top, C.deep],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          // taxta naqshi (yuqoriga qarab so'nadi)
          Positioned.fill(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [C.ink, Colors.transparent],
              ).createShader(r),
              child: CustomPaint(painter: _BoardPainter()),
            ),
          ),
          // oltin yorug'lik
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, .35),
                  radius: .8,
                  colors: [C.gold.withOpacity(.16), Colors.transparent],
                ),
              ),
            ),
          ),
          Positioned(
            left: 14, right: 14, top: 14,
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              _pill('Shaxmat', Icons.extension_outlined),
              _pill('Shashka', Icons.circle_outlined),
              _pill('Billiard', Icons.sports_baseball_outlined),
            ]),
          ),
          // donalar
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 56, 16, 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('♞︎',
                        style: TextStyle(fontSize: 96, height: 1, color: C.ink.withOpacity(.45))),
                    const SizedBox(width: 4),
                    Text('♚︎',
                        style: TextStyle(fontSize: 170, height: 1, color: C.ink.withOpacity(.95),
                            shadows: [Shadow(color: C.gold.withOpacity(.45), blurRadius: 30)])),
                    const SizedBox(width: 4),
                    Text('♜︎',
                        style: TextStyle(fontSize: 96, height: 1, color: C.ink.withOpacity(.45))),
                  ],
                ),
              ),
            ),
          ),
        ]),
      ),
    ));
  }
}

class _BoardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    const n = 8;
    final w = s.width / n;
    final rows = (s.height / w).ceil() + 1;
    final p = Paint()..color = C.ink.withOpacity(.07);
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < n; c++) {
        if ((r + c) % 2 == 0) {
          canvas.drawRect(Rect.fromLTWH(c * w, s.height - (r + 1) * w, w, w), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
