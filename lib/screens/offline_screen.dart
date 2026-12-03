import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_screen.dart';

class OfflineScreen extends StatefulWidget {
  final String game;
  const OfflineScreen({required this.game});
  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  int level = 1;
  int time = 0; // 0 = vaqtsiz (default)

  void _start(String mode) => Navigator.push(context, MaterialPageRoute(
      builder: (_) => GameScreen(game: widget.game, mode: mode, level: level, timeMs: time)));

  @override
  Widget build(BuildContext context) {
    const names = ['Oson', 'O\u2018rta', 'Qiyin'];
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(children: [
            const TopBar('Offline o\u2018yin'),
            const SizedBox(height: 6),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Vaqt', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                TimeChips(value: time, onChanged: (v) => setState(() => time = v)),
              ]),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                const Icon(Icons.smart_toy_outlined, size: 64),
                const SizedBox(height: 10),
                const Text('Kompyuterga qarshi',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('Qiyinchilik darajasini tanlang', style: TextStyle(color: C.muted)),
                const SizedBox(height: 16),
                Row(children: [
                  for (int i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => level = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: level == i ? C.ink : C.card2,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: C.line),
                          ),
                          child: Text(names[i],
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: level == i ? C.onInk : C.ink)),
                        ),
                      ),
                    ),
                  ],
                ]),
                const SizedBox(height: 16),
                WhiteButton('Boshlash', () => _start('ai'),
                    icon: const Icon(Icons.play_arrow_rounded)),
              ]),
            ),
            const SizedBox(height: 14),
            AppCard(
              onTap: () => _start('local'),
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Icon(Icons.groups_rounded, size: 64),
                SizedBox(height: 10),
                Text('Ikki kishi', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                Text('Do\u2018stingiz bilan o\u2018ynang', style: TextStyle(color: C.muted)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
