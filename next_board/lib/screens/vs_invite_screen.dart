import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../game/games.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/vs_view.dart';
import 'game_screen.dart';

const kInviteSeconds = 45;

/// Do'st chaqirganda chiqadigan to'liq ekranli "VS" oynasi.
class VsInviteScreen extends StatefulWidget {
  final Map<String, dynamic> c;
  const VsInviteScreen({super.key, required this.c});
  @override
  State<VsInviteScreen> createState() => _VsInviteScreenState();
}

class _VsInviteScreenState extends State<VsInviteScreen> {
  Timer? timer;
  StreamSubscription? sub;
  int left = kInviteSeconds;
  bool busy = false, done = false;
  Map<String, dynamic> me = {};

  String get game => (widget.c['game'] ?? 'chess') as String;
  String get id => widget.c['id'] as String;

  @override
  void initState() {
    super.initState();
    UserService.ref(AuthService.user!.uid).get().then((s) {
      if (mounted) setState(() => me = s.data() ?? {});
    });
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (busy || done || !mounted) return;
      setState(() => left--);
      if (left <= 0) _decline();
    });
    sub = FriendsService.challenge(id).listen((s) {
      final st = s.data()?['status'];
      if (st != null && st != 'pending' && !busy && !done) _close();
    }, onError: (_) {});
  }

  @override
  void dispose() {
    timer?.cancel();
    sub?.cancel();
    super.dispose();
  }

  void _close() {
    if (done) return;
    done = true;
    if (mounted) Navigator.of(context).pop();
  }

  void _decline() {
    if (done || busy) return;
    FriendsService.declineChallenge(id);
    _close();
  }

  Future<void> _accept() async {
    if (busy || done) return;
    setState(() => busy = true);
    try {
      final g = await FriendsService.acceptChallenge(widget.c);
      if (!mounted) return;
      done = true;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => GameScreen(game: g, mode: 'online', room: widget.c['room'] as String, timeMs: 600000)));
    } catch (e) {
      if (!mounted) return;
      toast(context, e is String ? 'Chaqiriq eskirgan: $e' : 'Xatolik: ${AuthService.errorText(e)}');
      busy = false;
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = UserService.ratingKey(game);
    final opp = VsPlayer(
      name: (widget.c['fromName'] ?? 'Do\u2018st') as String,
      username: (widget.c['fromUsername'] ?? '') as String,
      rating: (widget.c['fromRating'] as num?)?.toInt(),
      photo: widget.c['fromPhoto'] as String?,
      white: true,
    );
    final mine = VsPlayer(
      name: (me['name'] ?? AuthService.user?.displayName ?? 'Siz') as String,
      username: (me['username'] ?? '') as String,
      rating: (me[key] as num?)?.toInt(),
      photo: me['photo'] as String?,
      white: false,
    );
    return PopScope(
      canPop: false,
      onPopInvoked: (p) {
        if (!p) _decline();
      },
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [C.top, C.bg],
              center: Alignment(0, 0),
              radius: 1.2,
            ),
          ),
          child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 14),
              Text('DO\u2018STINGIZ CHAQIRYAPTI',
                  style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13)),
              const SizedBox(height: 4),
              Text('${gameName(game)}  \u2022  5 daqiqa',
                  style: TextStyle(color: C.muted, fontSize: 13)),
              const SizedBox(height: 8),
              Expanded(child: VsView(top: opp, bottom: mine)),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
                child: Column(children: [
                  Text('${widget.c['fromName'] ?? 'Do\u2018st'} sizni o\u2018yinga chaqirmoqda',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (left / kInviteSeconds).clamp(0.0, 1.0).toDouble(),
                      minHeight: 6,
                      backgroundColor: C.card2,
                      color: left <= 10 ? C.red : C.gold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('$left soniya', style: TextStyle(color: C.muted, fontSize: 12)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                child: Row(children: [
                  Expanded(child: DarkButton('Rad etish', busy ? null : _decline, icon: Icons.close_rounded, height: 54)),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: WhiteButton('Qabul qilish', _accept,
                        icon: const Icon(Icons.check_rounded), loading: busy),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
