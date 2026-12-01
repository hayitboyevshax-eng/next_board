import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/room_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_screen.dart';
import 'waiting_screen.dart';

class OnlineScreen extends StatefulWidget {
  final String game;
  const OnlineScreen({required this.game});
  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  final code = TextEditingController();
  bool busy = false;
  late final Future<int> count = RoomService.onlineCount();

  Future<void> _guard(Future<void> Function() f) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) toast(context, e is String ? e : 'Xatolik: ${AuthService.errorText(e)}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _quick() => _guard(() async {
        final (c, joined) = await RoomService.quick(widget.game);
        if (!mounted) return;
        if (joined) {
          Navigator.push(context, MaterialPageRoute(
              builder: (_) => GameScreen(game: widget.game, mode: 'online', room: c)));
        } else {
          Navigator.push(context, MaterialPageRoute(
              builder: (_) => WaitingScreen(code: c, game: widget.game, quick: true)));
        }
      });

  Future<void> _create() => _guard(() async {
        final c = await RoomService.create(widget.game);
        if (!mounted) return;
        Navigator.push(context, MaterialPageRoute(
            builder: (_) => WaitingScreen(code: c, game: widget.game)));
      });

  Future<void> _join() => _guard(() async {
        if (code.text.trim().length < 4) throw 'Xona kodini kiriting';
        final g = await RoomService.join(code.text);
        if (!mounted) return;
        Navigator.push(context, MaterialPageRoute(
            builder: (_) => GameScreen(game: g, mode: 'online', room: code.text.trim().toUpperCase())));
      });

  Widget _big(IconData ic, Color col, String t, String s, VoidCallback tap) => AppCard(
        onTap: busy ? null : tap,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        child: Row(children: [
          Icon(ic, size: 40, color: col),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(s, style: const TextStyle(color: C.muted, fontSize: 13)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, size: 26),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final guest = AuthService.user?.isAnonymous ?? false;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(children: [
            const TopBar('Online o\u2018yin'),
            const SizedBox(height: 6),
            _big(Icons.bolt_rounded, C.gold, 'Tezkor o\u2018yin', 'Darhol raqib topish', _quick),
            const SizedBox(height: 12),
            _big(Icons.add_rounded, Colors.white, 'Room yaratish',
                'Xona ochib do\u2018stingizni taklif qiling', _create),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(children: [
                const Icon(Icons.tag_rounded, color: C.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: code,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 6,
                    style: const TextStyle(letterSpacing: 3, fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(
                      hintText: 'Xona kodini kiriting',
                      hintStyle: TextStyle(letterSpacing: 0, fontWeight: FontWeight.w400, color: C.muted),
                      counterText: '',
                      border: InputBorder.none,
                    ),
                    onSubmitted: (_) => _join(),
                  ),
                ),
                IconButton(onPressed: busy ? null : _join, icon: const Icon(Icons.arrow_forward_rounded)),
              ]),
            ),
            const SizedBox(height: 14),
            DarkButton('Kirish', busy ? null : _join, height: 52),
            if (guest) ...[
              const SizedBox(height: 18),
              Row(children: const [
                Expanded(child: Divider(color: C.line)),
                Padding(padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('yoki', style: TextStyle(color: C.muted))),
                Expanded(child: Divider(color: C.line)),
              ]),
              const SizedBox(height: 14),
              WhiteButton('Google bilan kirish', () => _guard(AuthService.google),
                  icon: Container(
                    width: 24, height: 24,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: const Text('G',
                        style: TextStyle(color: Color(0xFF4285F4), fontWeight: FontWeight.w900, fontSize: 17)),
                  )),
            ],
            const SizedBox(height: 22),
            FutureBuilder<int>(
              future: count,
              builder: (c, s) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.circle, size: 9, color: C.green),
                const SizedBox(width: 6),
                Text('Online: ${s.data ?? 0}', style: const TextStyle(color: C.muted, fontSize: 13)),
              ]),
            ),
            const SizedBox(height: 16),
          ]),
        ),
      ),
    );
  }
}
