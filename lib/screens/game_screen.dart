import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../game/engine.dart';
import '../services/auth_service.dart';
import '../services/room_service.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../widgets/board_view.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

List<int>? _aiEntry(List<dynamic> a) {
  final m = (a[0] as GameEngine).aiMove(a[1] as int);
  return m == null ? null : [m.from, m.to];
}

class GameScreen extends StatefulWidget {
  final String game; // chess | checkers
  final String mode; // ai | local | online
  final int level;
  final String? room;
  const GameScreen({required this.game, required this.mode, this.level = 1, this.room});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late GameEngine engine = newEngine(widget.game);
  final List<GameEngine> hist = [];
  int? sel;
  List<Move> targets = [];
  Timer? ticker;
  int wMs = 300000, bMs = 300000;
  bool ended = false, thinking = false;

  StreamSubscription? sub;
  Map<String, dynamic>? room;
  bool iAmWhite = true;
  String myName = 'Siz';
  int myRating = 1200;
  String oppName = 'Raqib';
  int oppRating = 1200;

  bool get online => widget.mode == 'online';
  String get uid => AuthService.user!.uid;

  @override
  void initState() {
    super.initState();
    _loadMe();
    if (widget.mode == 'ai') {
      oppName = 'Kompyuter';
      oppRating = [800, 1300, 1800][widget.level.clamp(0, 2)];
    }
    if (widget.mode == 'local') {
      myName = 'Oq';
      oppName = 'Qora';
    }
    if (online) {
      sub = RoomService.watch(widget.room!).listen(_onRoom);
    }
    ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _loadMe() async {
    if (widget.mode == 'local') return;
    final d = (await UserService.ref(uid).get()).data();
    if (d != null && mounted) {
      setState(() {
        myName = d['name'] ?? 'Siz';
        myRating = d[UserService.ratingKey(widget.game)] ?? 1200;
      });
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    sub?.cancel();
    super.dispose();
  }

  bool get started => !online || room?['status'] == 'playing' || room?['status'] == 'finished';

  void _tick() {
    if (ended || !started || !mounted) return;
    setState(() {
      if (engine.whiteToMove) { wMs -= 1000; } else { bMs -= 1000; }
    });
    final out = engine.whiteToMove ? wMs <= 0 : bMs <= 0;
    if (out) {
      final winner = engine.whiteToMove ? 'black' : 'white';
      if (online) {
        if (iAmWhite == engine.whiteToMove) RoomService.finish(widget.room!, winner, 'time');
        else return; // raqib vaqti tugadi - uni raqibning o'zi yozadi
      }
      _finish(winner, 'Vaqt tugadi');
    }
  }

  // ---------- online ----------
  void _onRoom(DocumentSnapshot<Map<String, dynamic>> s) {
    final d = s.data();
    if (d == null || !mounted) return;
    room = d;
    iAmWhite = d['wUid'] == uid;
    final mine = iAmWhite ? 'w' : 'b', theirs = iAmWhite ? 'b' : 'w';
    oppName = d['${theirs}Name'] ?? 'Raqib';
    oppRating = d['${theirs}Rating'] ?? 1200;
    myName = d['${mine}Name'] ?? myName;
    final moves = List<String>.from(d['moves'] ?? []);
    for (int i = engine.plies; i < moves.length; i++) {
      final m = engine.decode(moves[i]);
      if (m == null) break;
      hist.add(engine.clone());
      engine.apply(m);
      sel = null; targets = [];
    }
    setState(() {});
    if (engine.outcome != null) {
      _finish(engine.outcome!, 'Yakunlandi');
    } else if (d['status'] == 'finished' && d['winner'] != null) {
      final r = d['reason'];
      _finish(d['winner'], r == 'resign' ? 'Taslim bo\u2018ldi' : (r == 'time' ? 'Vaqt tugadi' : 'Yakunlandi'));
    }
  }

  // ---------- o'yin ----------
  bool get canInteract {
    if (ended || thinking || !started) return false;
    if (widget.mode == 'ai') return engine.whiteToMove;
    if (online) return engine.whiteToMove == iAmWhite;
    return true;
  }

  void _tap(int sq) {
    if (!canInteract) return;
    if (sel != null) {
      final m = targets.where((t) => t.to == sq).toList();
      if (m.isNotEmpty) { _play(m.first); return; }
    }
    if (engine.board[sq] != null && engine.isWhitePiece(sq) == engine.whiteToMove) {
      if (online && engine.isWhitePiece(sq) != iAmWhite) return;
      setState(() { sel = sq; targets = engine.movesFrom(sq); });
      HapticFeedback.selectionClick();
    } else {
      setState(() { sel = null; targets = []; });
    }
  }

  void _play(Move m) {
    hist.add(engine.clone());
    final idx = engine.plies;
    engine.apply(m);
    HapticFeedback.lightImpact();
    setState(() { sel = null; targets = []; });
    if (online) {
      RoomService.sendMove(widget.room!, idx, m.encode());
      if (engine.outcome != null) {
        RoomService.finish(widget.room!, engine.outcome!, 'normal');
      }
    }
    if (engine.outcome != null) {
      _finish(engine.outcome!, 'Yakunlandi');
      return;
    }
    if (widget.mode == 'ai') _aiTurn();
  }

  Future<void> _aiTurn() async {
    setState(() => thinking = true);
    await Future.delayed(const Duration(milliseconds: 350));
    List<int>? mv;
    try {
      mv = await compute(_aiEntry, [engine.clone(), widget.level]);
    } catch (_) {
      final m = engine.clone().aiMove(widget.level);
      mv = m == null ? null : [m.from, m.to];
    }
    if (!mounted) return;
    final pick = mv;
    if (pick != null) {
      final m = engine.legalMoves().firstWhere((x) => x.from == pick[0] && x.to == pick[1]);
      hist.add(engine.clone());
      engine.apply(m);
    }
    setState(() => thinking = false);
    if (engine.outcome != null) _finish(engine.outcome!, 'Yakunlandi');
  }

  Future<void> _finish(String outcome, String reason) async {
    if (ended) return;
    ended = true;
    ticker?.cancel();
    setState(() {});
    if (widget.mode == 'local') {
      final title = outcome == 'draw' ? 'Durang' : (outcome == 'white' ? 'Oq g\u2018alaba qildi!' : 'Qora g\u2018alaba qildi!');
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (_) => ResultScreen(kind: outcome == 'draw' ? 'draw' : 'win', title: title,
              sub: reason, reward: null, game: widget.game, mode: 'local', level: widget.level)));
      return;
    }
    final myColor = (widget.mode == 'ai' || iAmWhite) ? 'white' : 'black';
    final res = outcome == 'draw' ? 'draw' : (outcome == myColor ? 'win' : 'loss');
    Reward? reward;
    try {
      reward = await UserService.record(
        uid: uid, game: widget.game, result: res, mode: widget.mode,
        oppRating: oppRating, oppName: oppName);
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(
        builder: (_) => ResultScreen(
              kind: res,
              title: res == 'win' ? 'G\u2018alaba!' : (res == 'loss' ? 'Mag\u2018lubiyat' : 'Durang'),
              sub: reason,
              reward: reward,
              game: widget.game,
              mode: widget.mode,
              level: widget.level,
              room: widget.room,
            )));
  }

  Future<bool> _confirm(String t, String s) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t),
        content: Text(s),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Yo\u2018q')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ha')),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _resign() async {
    if (ended) return;
    if (!await _confirm('Taslim bo\u2018lish', 'Haqiqatan ham taslim bo\u2018lasizmi?')) return;
    final loser = (widget.mode == 'local') ? (engine.whiteToMove ? 'white' : 'black') : (iAmWhite || widget.mode == 'ai' ? 'white' : 'black');
    final winner = loser == 'white' ? 'black' : 'white';
    if (online) await RoomService.finish(widget.room!, winner, 'resign');
    _finish(winner, 'Taslim bo\u2018ldi');
  }

  Future<void> _onBack() async {
    if (ended) { Navigator.pop(context); return; }
    if (online || widget.mode == 'ai') {
      if (online && room?['status'] != 'playing') { Navigator.pop(context); return; }
      if (await _confirm('Chiqish', online ? 'Chiqsangiz, taslim bo\u2018lgan hisoblanasiz.' : 'O\u2018yin tugatiladi. Chiqasizmi?')) {
        if (online) {
          await RoomService.finish(widget.room!, iAmWhite ? 'black' : 'white', 'resign');
          _finish(iAmWhite ? 'black' : 'white', 'Taslim bo\u2018ldi');
        } else if (mounted) {
          Navigator.pop(context);
        }
      }
    } else {
      if (await _confirm('Chiqish', 'O\u2018yin tugatiladi. Chiqasizmi?') && mounted) Navigator.pop(context);
    }
  }

  void _undo() {
    if (thinking || ended || hist.isEmpty) return;
    setState(() {
      final back = widget.mode == 'ai' ? 2 : 1;
      for (int i = 0; i < back && hist.isNotEmpty; i++) {
        engine = hist.removeLast();
      }
      sel = null; targets = [];
    });
  }

  void _more() {
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!online)
            ListTile(
              leading: const Icon(Icons.undo_rounded),
              title: const Text('Yurishni qaytarish'),
              onTap: () { Navigator.pop(c); _undo(); },
            ),
          if (!online)
            ListTile(
              leading: const Icon(Icons.refresh_rounded),
              title: const Text('Yangi o\u2018yin'),
              onTap: () {
                Navigator.pop(c);
                Navigator.pushReplacement(context, MaterialPageRoute(
                    builder: (_) => GameScreen(game: widget.game, mode: widget.mode, level: widget.level)));
              },
            ),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Chiqish'),
            onTap: () { Navigator.pop(c); _onBack(); },
          ),
        ]),
      ),
    );
  }

  void _chat() {
    if (!online) { toast(context, 'Chat faqat online o\u2018yinda mavjud'); return; }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => _ChatSheet(code: widget.room!, name: myName),
    );
  }

  String _fmt(int ms) {
    final s = (ms < 0 ? 0 : ms) ~/ 1000;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Widget _bar(String name, int? rating, int ms, bool white, bool active) {
    final low = active && ms <= 30000;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: active
              ? const [Color(0xFF26262B), Color(0xFF17171A)]
              : const [Color(0xFF17171A), Color(0xFF121214)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: active ? Colors.white54 : C.line, width: active ? 1.4 : 1),
        boxShadow: active
            ? const [BoxShadow(color: Color(0x33FFFFFF), blurRadius: 14)]
            : null,
      ),
      child: Row(children: [
        Avatar(name, size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 2),
            Row(children: [
              Container(
                width: 12, height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: white ? Colors.white : const Color(0xFF0B0B0C),
                  border: Border.all(color: white ? Colors.black54 : Colors.white70, width: 1.2),
                ),
              ),
              const SizedBox(width: 6),
              Text(rating == null ? (white ? 'Oq' : 'Qora') : '$rating',
                  style: const TextStyle(color: C.gold, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ]),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: low ? C.red : (active ? Colors.white : C.card2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(_fmt(ms),
              style: TextStyle(
                fontSize: 21, fontWeight: FontWeight.w800,
                color: low ? Colors.white : (active ? Colors.black : Colors.white70),
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final flip = online && !iAmWhite;
    final topWhite = flip;
    final topName = widget.mode == 'local' ? 'Qora' : oppName;
    final botName = widget.mode == 'local' ? 'Oq' : myName;
    final topRating = widget.mode == 'local' ? null : oppRating;
    final botRating = widget.mode == 'local' ? null : myRating;
    final waiting = online && room?['status'] == 'waiting';
    return PopScope(
      canPop: false,
      onPopInvoked: (p) { if (!p) _onBack(); },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(children: [
              _bar(topName, topRating, topWhite ? wMs : bMs, topWhite,
                  !ended && engine.whiteToMove == topWhite),
              const SizedBox(height: 10),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(children: [
                      BoardView(
                        engine: engine, game: widget.game, flip: flip,
                        selected: sel, targets: targets, onTap: _tap),
                      if (thinking)
                        const Positioned(
                          right: 8, top: 8,
                          child: SizedBox(width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: C.gold)),
                        ),
                      if (waiting)
                        Positioned.fill(child: Container(
                          color: Colors.black54, alignment: Alignment.center,
                          child: const Text('Raqib kutilmoqda...'))),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _bar(botName, botRating, topWhite ? bMs : wMs, !topWhite,
                  !ended && engine.whiteToMove == !topWhite),
              const SizedBox(height: 12),
              Row(children: [
                _action(Icons.chat_bubble_outline_rounded, 'Chat', _chat),
                const SizedBox(width: 10),
                _action(Icons.flag_outlined, 'Taslim bo\u2018lish', _resign, color: const Color(0xFFFF7B7B)),
                const SizedBox(width: 10),
                _action(Icons.more_vert_rounded, 'Yana', _more),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _action(IconData ic, String t, VoidCallback tap, {Color? color}) => Expanded(
        child: Material(
          color: C.card,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: tap,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: C.line),
              ),
              child: Column(children: [
                Icon(ic, size: 22, color: color ?? Colors.white),
                const SizedBox(height: 3),
                Text(t, style: TextStyle(fontSize: 12, color: color ?? Colors.white70)),
              ]),
            ),
          ),
        ),
      );
}

class _ChatSheet extends StatefulWidget {
  final String code, name;
  const _ChatSheet({required this.code, required this.name});
  @override
  State<_ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<_ChatSheet> {
  final ctrl = TextEditingController();
  void _send() {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();
    RoomService.say(widget.code, widget.name, t);
  }

  @override
  Widget build(BuildContext context) {
    final me = AuthService.user!.uid;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .55,
        child: Column(children: [
          const SizedBox(height: 12),
          const Text('Chat', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const Divider(color: C.line),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: RoomService.chat(widget.code),
              builder: (c, s) {
                final docs = s.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(child: Text('Xabarlar yo\u2018q', style: TextStyle(color: C.muted)));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (c, i) {
                    final d = docs[i].data();
                    final mine = d['uid'] == me;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: mine ? Colors.white : C.card2,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(d['text'] ?? '',
                            style: TextStyle(color: mine ? Colors.black : Colors.white)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: ctrl,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'Xabar yozing...',
                    filled: true, fillColor: C.card2,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                  ),
                ),
              ),
              IconButton(onPressed: _send, icon: const Icon(Icons.send_rounded)),
            ]),
          ),
        ]),
      ),
    );
  }
}
