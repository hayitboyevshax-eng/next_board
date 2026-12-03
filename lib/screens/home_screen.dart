import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/shop_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_select_screen.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const HomeScreen({required this.onTab});

  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final name = AuthService.user?.displayName;
    final shown = (name == null || name.trim().isEmpty) ? 'o‘yinchi' : name.trim();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF17171B), C.bg],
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
              const Crown(size: 28, color: C.gold),
              const SizedBox(width: 8),
              const Text('NEXT BOARD',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const Spacer(),
              GestureDetector(
                onTap: () => onTab(3),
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
            const Text('Bugun qaysi o‘yinni o‘ynaymiz?',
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
                  foregroundColor: Colors.black,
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

            // --- ikkilamchi bo'limlar ---
            Row(children: [
              _Tile(Icons.emoji_events_outlined, 'Reyting', () => onTab(1)),
              const SizedBox(width: 8),
              _Tile(Icons.group_outlined, 'Do‘stlar', () => onTab(2)),
              const SizedBox(width: 8),
              _Tile(Icons.storefront_outlined, 'Do\u2018kon', () => push(const ShopScreen())),
              const SizedBox(width: 8),
              _Tile(Icons.person_outline_rounded, 'Profil', () => onTab(3)),
              const SizedBox(width: 8),
              _Tile(Icons.settings_outlined, 'Sozlama', () => push(const SettingsScreen())),
            ]),
            const SizedBox(height: 12),
            const Center(
              child: Text('v$kAppVersion', style: TextStyle(color: C.muted, fontSize: 11)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Tile(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: C.card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 78,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: C.line),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 26),
              const SizedBox(height: 6),
              Text(label,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white70)),
            ]),
          ),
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
          color: Colors.black38,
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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: C.line),
          gradient: const LinearGradient(
            colors: [Color(0xFF232328), Color(0xFF111113)],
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
              shaderCallback: (r) => const LinearGradient(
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
            left: 14, top: 14,
            child: Row(children: [
              _pill('Shaxmat', Icons.extension_outlined),
              const SizedBox(width: 8),
              _pill('Shashka', Icons.circle_outlined),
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
    );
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
