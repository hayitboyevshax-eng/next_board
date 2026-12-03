import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import 'package:flutter/services.dart';
import '../services/room_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_screen.dart';

class WaitingScreen extends StatefulWidget {
  final String code, game;
  final bool quick;
  const WaitingScreen({required this.code, required this.game, this.quick = false});
  @override
  State<WaitingScreen> createState() => _WaitingScreenState();
}

class _WaitingScreenState extends State<WaitingScreen> {
  StreamSubscription? sub;
  bool started = false;

  @override
  void initState() {
    super.initState();
    sub = RoomService.watch(widget.code).listen((s) {
      if (started || !mounted) return;
      if (s.data()?['status'] == 'playing') {
        started = true;
        Navigator.pushReplacement(context, MaterialPageRoute(
            builder: (_) => GameScreen(game: widget.game, mode: 'online', room: widget.code, timeMs: 600000)));
      }
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    if (!started) RoomService.cancel(widget.code);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const TopBar('Raqib kutilmoqda'),
          const Spacer(),
          SizedBox(width: 56, height: 56,
              child: CircularProgressIndicator(strokeWidth: 3, color: C.ink)),
          const SizedBox(height: 28),
          Text(widget.quick ? 'Raqib qidirilmoqda...' : 'Xona kodi',
              style: TextStyle(color: C.muted, fontSize: 15)),
          if (!widget.quick) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: widget.code));
                toast(context, 'Kod nusxalandi');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                decoration: BoxDecoration(
                  color: C.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(widget.code,
                      style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800, letterSpacing: 8)),
                  const SizedBox(width: 12),
                  Icon(Icons.copy_rounded, color: C.muted),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Text('Kodni do\u2018stingizga yuboring', style: TextStyle(color: C.muted)),
          ],
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(18),
            child: DarkButton('Bekor qilish', () => Navigator.pop(context)),
          ),
        ]),
      ),
    );
  }
}
