import 'dart:async';
import 'package:flutter/material.dart';
import '../game/games.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../services/room_service.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/vs_view.dart';
import 'game_screen.dart';
import 'vs_invite_screen.dart';

/// Chaqiruvchi tomondagi kutish ekrani (VS ko'rinishida).
class ChallengeWaitScreen extends StatefulWidget {
  final String friendUid, game, challengeId, room;
  const ChallengeWaitScreen({
    super.key,
    required this.friendUid,
    required this.game,
    required this.challengeId,
    required this.room,
  });
  @override
  State<ChallengeWaitScreen> createState() => _ChallengeWaitScreenState();
}

class _ChallengeWaitScreenState extends State<ChallengeWaitScreen> {
  StreamSubscription? chSub, roomSub;
  Timer? timer;
  int left = kInviteSeconds;
  bool started = false, closed = false;
  Map<String, dynamic> me = {}, friend = {};

  @override
  void initState() {
    super.initState();
    UserService.ref(AuthService.user!.uid).get().then((s) {
      if (mounted) setState(() => me = s.data() ?? {});
    });
    UserService.ref(widget.friendUid).get().then((s) {
      if (mounted) setState(() => friend = s.data() ?? {});
    });
    chSub = FriendsService.challenge(widget.challengeId).listen((s) {
      final st = s.data()?['status'];
      if (st == 'declined') _end('Do\u2018stingiz chaqiriqni rad etdi');
    }, onError: (_) {});
    roomSub = RoomService.watch(widget.room).listen((s) {
      if (started || closed || !mounted) return;
      if (s.data()?['status'] == 'playing') {
        started = true;
        Navigator.pushReplacement(context, MaterialPageRoute(
            builder: (_) => GameScreen(game: widget.game, mode: 'online', room: widget.room)));
      }
    }, onError: (_) {});
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (started || closed || !mounted) return;
      setState(() => left--);
      if (left <= 0) _end('Do\u2018stingiz javob bermadi');
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    chSub?.cancel();
    roomSub?.cancel();
    if (!started) {
      FriendsService.cancelChallenge(widget.challengeId);
      RoomService.cancel(widget.room);
    }
    super.dispose();
  }

  void _end(String msg) {
    if (closed || started || !mounted) return;
    closed = true;
    toast(context, msg);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final key = UserService.ratingKey(widget.game);
    final mine = VsPlayer(
      name: (me['name'] ?? AuthService.user?.displayName ?? 'Siz') as String,
      username: (me['username'] ?? '') as String,
      rating: (me[key] as num?)?.toInt(),
      photo: me['photo'] as String?,
      white: true,
    );
    final opp = VsPlayer(
      name: (friend['name'] ?? 'Do\u2018st') as String,
      username: (friend['username'] ?? '') as String,
      rating: (friend[key] as num?)?.toInt(),
      photo: friend['photo'] as String?,
      white: false,
    );
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0xFF26262B), C.bg],
            center: Alignment(0, 0),
            radius: 1.2,
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            const SizedBox(height: 14),
            const Text('CHAQIRIQ YUBORILDI',
                style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13)),
            const SizedBox(height: 4),
            Text('${gameName(widget.game)}  \u2022  5 daqiqa',
                style: const TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(height: 8),
            Expanded(child: VsView(top: mine, bottom: opp)),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const SizedBox(
                      width: 16, height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                  const SizedBox(width: 10),
                  Text('${friend['name'] ?? 'Do\u2018st'} javobini kutmoqdamiz...',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 4),
                Text('$left soniya', style: const TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: DarkButton('Bekor qilish', () => Navigator.of(context).pop(),
                  icon: Icons.close_rounded, height: 54),
            ),
          ]),
        ),
      ),
    );
  }
}
