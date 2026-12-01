import 'package:flutter/material.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'leaderboard_screen.dart';
import 'profile_screen.dart';

class Shell extends StatefulWidget {
  const Shell();
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int idx = 0;
  void go(int i) => setState(() => idx = i);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: idx == 0,
      onPopInvoked: (didPop) { if (!didPop) go(0); },
      child: Scaffold(
        body: IndexedStack(index: idx, children: [
          HomeScreen(onTab: go),
          LeaderboardScreen(onBack: () => go(0)),
          ProfileScreen(),
        ]),
        bottomNavigationBar: idx == 0 ? null : _Nav(idx: idx, onTap: go),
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
    Widget item(int i, IconData ic, String t) {
      final on = idx == i;
      return Expanded(
        child: InkWell(
          onTap: () => onTap(i),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              decoration: BoxDecoration(
                color: on ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(ic, size: 22, color: on ? Colors.black : C.muted),
            ),
            const SizedBox(height: 3),
            Text(t, style: TextStyle(fontSize: 11, color: on ? Colors.white : C.muted)),
          ]),
        ),
      );
    }
    return Container(
      decoration: const BoxDecoration(
        color: C.card,
        border: Border(top: BorderSide(color: C.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            item(0, Icons.home_rounded, 'Bosh'),
            item(1, Icons.emoji_events_rounded, 'Reyting'),
            item(2, Icons.person_rounded, 'Profil'),
          ]),
        ),
      ),
    );
  }
}
