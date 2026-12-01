import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_select_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const HomeScreen({required this.onTab});

  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          colors: [Color(0xFF26262B), C.bg],
          center: Alignment(0, -.45),
          radius: 1.1,
        ),
      ),
      child: SafeArea(
        child: Stack(children: [
          Positioned(
            left: 20, right: 20, top: 130, bottom: 250,
            child: FittedBox(
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('\u265C\uFE0E', style: TextStyle(fontSize: 120, color: Colors.white.withOpacity(.22))),
                Text('\u265A\uFE0E', style: TextStyle(fontSize: 240, color: Colors.white.withOpacity(.9),
                    shadows: const [Shadow(color: Colors.black54, blurRadius: 12)])),
                Text('\u265E\uFE0E', style: TextStyle(fontSize: 190, color: Colors.white.withOpacity(.55))),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(children: [
              const SizedBox(height: 28),
              const Crown(size: 50),
              const Text('NEXT BOARD',
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, letterSpacing: 1)),
              const SizedBox(height: 4),
              Text('Salom, ${AuthService.user?.displayName ?? 'o\u2018yinchi'}  \u2022  Play \u2022 Think \u2022 Win',
                  style: const TextStyle(color: C.muted, fontSize: 14)),
              const Spacer(),
              WhiteButton('O\u2018ynash', () => push(const GameSelectScreen()),
                  icon: const Icon(Icons.play_arrow_rounded, size: 28)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: DarkButton('Reyting', () => onTab(1), icon: Icons.emoji_events_outlined)),
                const SizedBox(width: 10),
                Expanded(child: DarkButton('Do\u2018stlar', () => onTab(2), icon: Icons.group_outlined)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: DarkButton('Profil', () => onTab(3), icon: Icons.person_outline_rounded)),
                const SizedBox(width: 10),
                Expanded(child: DarkButton('Sozlamalar', () => push(const SettingsScreen()), icon: Icons.settings_outlined)),
              ]),
              const SizedBox(height: 18),
              const Text('The best board game platform  \u2022  v$kAppVersion',
                  style: TextStyle(color: C.muted, fontSize: 11)),
              const SizedBox(height: 10),
            ]),
          ),
        ]),
      ),
    );
  }
}
