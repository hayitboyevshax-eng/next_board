import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import 'package:flutter/services.dart';
import '../game/engine.dart';
import '../game/games.dart';
import '../game/place_engines.dart';
import '../services/auth_service.dart';
import '../services/lan_service.dart';
import '../services/room_service.dart';
import '../services/sfx.dart';
import '../services/shop_service.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../widgets/board_view.dart';
import '../widgets/place_board_view.dart';
import '../widgets/common.dart';
import '../widgets/clan_widgets.dart';
import 'player_profile_screen.dart';
import 'result_screen.dart';

List<int>? _aiEntry(List<dynamic> a) {
  final m = (a[0] as GameEngine).aiMove(a[1] as int);
  return m == null ? null : [m.from, m.to];
}

class GameScreen extends StatefulWidget {
  final String game; // chess | checkers | giveaway | reversi | connect4 | gomoku
  final String mode; // ai | local | online
  final int level;
  final String? room;
  final LanConn? lan; // mode == 'lan' (hotspot)
  final bool lanWhite;
  final String? lanOppName;
  final int timeMs; // 0 = vaqtsiz (faqat reytingsiz rejimlarda)
  const GameScreen({
    required this.game,
    required this.mode,
    this.level = 1,
    this.room,
    this.lan,
    this.lanWhite = true,
    this.lanOppName,
    this.timeMs = 300000,
  });
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late GameEngine engine = newEngine(widget.game);
  final List<GameEngine> hist = [];
  int? sel;
  List<Move> targets = [];
  Timer? ticker;
  late int wMs = widget.timeMs == 0 ? 1 << 40 : widget.timeMs;
  late int bMs = widget.timeMs == 0 ? 1 << 40 : widget.timeMs;
  bool ended = false, thinking = false;

  StreamSubscription? sub;
  Map<String, dynamic>? room;
  bool iAmWhite = true;
  String myName = 'Siz';
  int myRating = 1200;
  String oppName = 'Raqib';
  int oppRating = 1200;
  String? oppUid; // online: raqib uid'si
  Map<String, dynamic>? oppUser, meUser; // ID / username / ramka uchun

  /// Yurish ovozi (yurishdan OLDIN chaqiriladi — urish aniqlanishi uchun)
  bool _isCapture(Move m) => m.caps.isNotEmpty || m.ep || engine.board[m.to] != null;
  void _sfxFor(Move m) {
    // Ovoz dona katakka qo'nayotgan paytda eshitilsin (animatsiya sekinlashgani uchun)
    final dr = ((m.from ~/ 8) - (m.to ~/ 8)).abs(), dc = ((m.from % 8) - (m.to % 8)).abs();
    final dist = dr > dc ? dr : dc;
    final delay = ((380 + 70 * dist) * .75).round();
    _isCapture(m) ? Sfx.capture(delayMs: delay) : Sfx.move(delayMs: delay);
  }

  GameInfo get ginfo => gameInfo(widget.game);
  bool get online => widget.mode == 'online';
  bool get untimed => widget.timeMs == 0 && !online;
  bool get isLan => widget.mode == 'lan' && widget.lan != null;
  final List<_LanMsg> lanChat = [];
  final ValueNotifier<int> lanChatTick = ValueNotifier(0);
  bool chatOpen = false;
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
      myName = gameInfo(widget.game).firstName;
      oppName = gameInfo(widget.game).secondName;
    }
    if (online) {
      sub = RoomService.watch(widget.room!).listen(_onRoom);
    }
    if (isLan) {
      iAmWhite = widget.lanWhite;
      oppName = widget.lanOppName ?? 'Raqib';
      myName = AuthService.user?.displayName ?? 'Siz';
      final c = widget.lan!;
      c.onMessage = _onLan;
      c.onClosed = _onLanClosed;
      c.startKeepAlive();
    }
    ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _loadMe() async {
    if (widget.mode == 'local' || widget.mode == 'lan') return;
    Map<String, dynamic>? d;
    try {
      d = (await UserService.ref(uid).get(const GetOptions(source: Source.cache))).data();
    } catch (_) {}
    if (d == null || d.isEmpty) {
      try {
        d = (await UserService.ref(uid).get().timeout(const Duration(seconds: 4))).data();
      } catch (_) {}
    }
    final data = d;
    if (data != null && mounted) {
      setState(() {
        meUser = data;
        myName = data['name'] ?? 'Siz';
        myRating = data[UserService.ratingKey(widget.game)] ?? 1200;
      });
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    _undoTimeout?.cancel();
    sub?.cancel();
    if (isLan) {
      widget.lan!.onMessage = null;
      widget.lan!.onClosed = null;
      widget.lan!.close();
    }
    lanChatTick.dispose();
    super.dispose();
  }

  bool get started => !online || room?['status'] == 'playing' || room?['status'] == 'finished';

  void _tick() {
    if (ended || !started || !mounted || untimed) return;
    setState(() {
      if (engine.whiteToMove) { wMs -= 1000; } else { bMs -= 1000; }
    });
    final out = engine.whiteToMove ? wMs <= 0 : bMs <= 0;
    if (out) {
      final winner = engine.whiteToMove ? 'black' : 'white';
      if (online || isLan) {
        if (iAmWhite == engine.whiteToMove) {
          if (online) {
            RoomService.finish(widget.room!, winner, 'time');
          } else {
            widget.lan!.send({'t': 'time'});
          }
        } else {
          return; // raqib vaqti tugadi - uni raqibning o'zi yozadi
        }
      }
      _finish(winner, 'Vaqt tugadi');
    }
  }

  // ---------- online ----------
  Future<void> _loadOpp(String ouid) async {
    try {
      final u = (await UserService.ref(ouid).get()).data();
      if (u != null && mounted) setState(() => oppUser = u);
    } catch (_) {}
  }

  void _onRoom(DocumentSnapshot<Map<String, dynamic>> s) {
    final d = s.data();
    if (d == null || !mounted) return;
    room = d;
    iAmWhite = d['wUid'] == uid;
    final mine = iAmWhite ? 'w' : 'b', theirs = iAmWhite ? 'b' : 'w';
    oppName = d['${theirs}Name'] ?? 'Raqib';
    oppRating = d['${theirs}Rating'] ?? 1200;
    myName = d['${mine}Name'] ?? myName;
    final ouid = d['${theirs}Uid'] as String?;
    if (ouid != null && ouid != oppUid) {
      oppUid = ouid;
      _loadOpp(ouid);
    }
    final moves = List<String>.from(d['moves'] ?? []);
    bool? lastCap;
    for (int i = engine.plies; i < moves.length; i++) {
      final m = engine.decode(moves[i]);
      if (m == null) break;
      lastCap = _isCapture(m);
      hist.add(engine.clone());
      engine.apply(m);
      sel = null; targets = [];
    }
    if (lastCap != null) { lastCap ? Sfx.capture(delayMs: 450) : Sfx.move(delayMs: 450); }
    _postMove();
    setState(() {});
    if (engine.outcome != null) {
      _finish(engine.outcome!, 'Yakunlandi');
    } else if (d['status'] == 'finished' && d['winner'] != null) {
      final r = d['reason'];
      _finish(d['winner'], r == 'resign' ? 'Taslim bo\u2018ldi' : (r == 'time' ? 'Vaqt tugadi' : 'Yakunlandi'));
    }
  }

  // ---------- hotspot (LAN) ----------
  void _onLan(Map<String, dynamic> msg) {
    if (!mounted || ended) return;
    switch (msg['t']) {
      case 'move':
        final i = msg['i'];
        if (i is! int || i != engine.plies) return;
        final m = engine.decode('${msg['m']}');
        if (m == null) return;
        _sfxFor(m);
        hist.add(engine.clone());
        engine.apply(m);
        HapticFeedback.lightImpact();
        setState(() { sel = null; targets = []; });
        _postMove();
        if (engine.outcome != null) _finish(engine.outcome!, 'Yakunlandi');
        break;
      case 'undo_req':
        final p = msg['p'];
        if (p is int) _onUndoRequest(p);
        break;
      case 'undo_ok':
        final p = msg['p'];
        _undoTimeout?.cancel();
        if (undoPending && p is int) {
          _applyUndoTo(p);
          toast(context, 'Raqib rozi bo\u2018ldi \u2014 yurish qaytarildi');
        }
        break;
      case 'undo_no':
        _undoTimeout?.cancel();
        if (undoPending) {
          setState(() => undoPending = false);
          toast(context, 'Raqib rad etdi');
        }
        break;
      case 'resign':
        _finish(iAmWhite ? 'white' : 'black', 'Raqib taslim bo\u2018ldi');
        break;
      case 'time':
        _finish(iAmWhite ? 'white' : 'black', 'Vaqt tugadi');
        break;
      case 'chat':
        final t = '${msg['x'] ?? ''}'.trim();
        if (t.isEmpty) return;
        lanChat.add(_LanMsg(false, t));
        lanChatTick.value++;
        if (!chatOpen) toast(context, '$oppName: $t');
        break;
    }
  }

  void _onLanClosed() {
    if (!mounted || ended) return;
    ended = true;
    ticker?.cancel();
    setState(() {});
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('Aloqa uzildi'),
        content: const Text('Raqib bilan aloqa yo\u2018qoldi. Hotspot / Wi-Fi ulanishini tekshiring.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
            },
            child: const Text('Bosh sahifa'),
          ),
        ],
      ),
    );
  }

  void _lanSay(String text) {
    lanChat.add(_LanMsg(true, text));
    lanChatTick.value++;
    widget.lan!.send({'t': 'chat', 'x': text});
  }

  // ---------- o'yin ----------
  bool get canInteract {
    if (ended || thinking || !started) return false;
    if (isLan) return engine.whiteToMove == iAmWhite && !undoPending;
    if (widget.mode == 'ai') return engine.whiteToMove;
    if (online) return engine.whiteToMove == iAmWhite;
    return true;
  }

  /// Shashkada olish majburiy bo'lsa — olishi mumkin bo'lgan donalar katakchalari
  Set<int> get _mustFrom {
    if (engine is! CheckersEngine || !canInteract) return const {};
    final ms = engine.legalMoves();
    if (ms.isEmpty || ms.first.caps.isEmpty) return const {};
    return {for (final m in ms) m.from};
  }

  bool get _offline => widget.mode == 'ai' || widget.mode == 'local';

  // ---------- LAN: kelishib yurishni qaytarish ----------
  bool undoPending = false; // so'rov yuborilgan, javob kutilmoqda
  Timer? _undoTimeout;
  bool undoAsked = false; // raqib so'rovi dialogi ochiq

  /// Mening oxirgi yurishimdan OLDINGI holat (plies). Yo'q bo'lsa null.
  int? get _lanUndoTarget {
    for (int i = hist.length - 1; i >= 0; i--) {
      if (hist[i].whiteToMove == iAmWhite) return hist[i].plies;
    }
    return null;
  }

  bool get _canUndo {
    if (_offline) return !(hist.isEmpty || thinking || ended);
    if (isLan) return !(ended || undoPending || _lanUndoTarget == null);
    return false;
  }

  void _applyUndoTo(int p) {
    final idx = hist.lastIndexWhere((h) => h.plies == p);
    if (idx < 0) return;
    setState(() {
      engine = hist[idx];
      hist.removeRange(idx, hist.length);
      sel = null; targets = [];
      undoPending = false;
    });
  }

  void _lanUndoRequest() {
    if (!isLan || !_canUndo) return;
    final p = _lanUndoTarget!;
    widget.lan!.send({'t': 'undo_req', 'p': p});
    setState(() => undoPending = true);
    toast(context, 'Raqibga so\u2018rov yuborildi\u2026');
    _undoTimeout?.cancel();
    _undoTimeout = Timer(const Duration(seconds: 20), () {
      if (!mounted || !undoPending) return;
      setState(() => undoPending = false);
      toast(context, 'Raqib javob bermadi');
    });
  }

  Future<void> _onUndoRequest(int p) async {
    if (undoAsked) return;
    undoAsked = true;
    final ok = await _confirm(
        'Yurishni qaytarish', '$oppName yurishni qaytarishni so\u2018rayapti. Rozimisiz?');
    undoAsked = false;
    if (!mounted || ended) return;
    final has = hist.any((h) => h.plies == p);
    if (ok && has) {
      widget.lan!.send({'t': 'undo_ok', 'p': p});
      _applyUndoTo(p);
    } else {
      widget.lan!.send({'t': 'undo_no'});
    }
  }

  void _tap(int sq) {
    if (!canInteract) return;
    if (engine is PlaceEngine) {
      final mv = engine.legalMoves().where((x) => x.from == sq && x.to == sq).toList();
      if (mv.isNotEmpty) _play(mv.first);
      return;
    }
    if (sel != null) {
      final m = targets.where((t) => t.to == sq).toList();
      if (m.isNotEmpty) { _play(m.first); return; }
    }
    if (engine.board[sq] != null && engine.isWhitePiece(sq) == engine.whiteToMove) {
      if ((online || isLan) && engine.isWhitePiece(sq) != iAmWhite) return;
      setState(() { sel = sq; targets = engine.movesFrom(sq); });
      HapticFeedback.selectionClick();
    } else {
      setState(() { sel = null; targets = []; });
    }
  }

  void _play(Move m) {
    _sfxFor(m);
    hist.add(engine.clone());
    final idx = engine.plies;
    engine.apply(m);
    HapticFeedback.lightImpact();
    setState(() { sel = null; targets = []; });
    if (isLan) {
      widget.lan!.send({'t': 'move', 'i': idx, 'm': m.encode()});
    }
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
    _postMove();
    if (widget.mode == 'ai' && !engine.whiteToMove) _aiTurn();
  }

  /// Reversi: yurish o'tkazib yuborilganda xabar beradi.
  void _postMove() {
    final e = engine;
    if (e is! PlaceEngine || e.info != 'pass' || !mounted) return;
    if (widget.mode == 'local') {
      toast(context, 'Yurish uchun joy yo\u2018q \u2014 navbat o\u2018tdi');
      return;
    }
    final skippedWhite = !e.whiteToMove;
    final mineWhite = (widget.mode == 'ai') ? true : iAmWhite;
    toast(context, skippedWhite == mineWhite
        ? 'Sizda yurish yo\u2018q \u2014 navbat o\u2018tdi'
        : 'Raqibda yurish yo\u2018q \u2014 navbat sizda');
  }

  Future<void> _aiTurn() async {
    setState(() => thinking = true);
    final minWait = Future.delayed(Duration(milliseconds: 900 + (DateTime.now().millisecondsSinceEpoch % 700))); // inson kabi o'ylab yuradi; oldingi yurish animatsiyasi tugasin
    List<int>? mv;
    try {
      mv = await compute(_aiEntry, [engine.clone(), widget.level]);
    } catch (_) {
      final m = engine.clone().aiMove(widget.level);
      mv = m == null ? null : [m.from, m.to];
    }
    await minWait; // hisoblash va kutish parallel: ortiqcha kechikish yo'q
    if (!mounted) return;
    final pick = mv;
    if (pick != null) {
      final m = engine.legalMoves().firstWhere((x) => x.from == pick[0] && x.to == pick[1]);
      _sfxFor(m);
      hist.add(engine.clone());
      engine.apply(m);
    }
    setState(() => thinking = false);
    if (engine.outcome != null) {
      _finish(engine.outcome!, 'Yakunlandi');
    } else {
      _postMove();
      if (!engine.whiteToMove && mounted) _aiTurn();
    }
  }

  Future<void> _finish(String outcome, String reason) async {
    if (ended) return;
    ended = true;
    ticker?.cancel();
    final soundDone = Sfx.end(); // natija ekrani ovoz tugagach ochiladi
    setState(() {});
    if (widget.mode == 'local') {
      final title = outcome == 'draw' ? 'Durang' : (outcome == 'white' ? '${ginfo.firstName} g\u2018alaba qildi!' : '${ginfo.secondName} g\u2018alaba qildi!');
      await soundDone;
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (_) => ResultScreen(kind: outcome == 'draw' ? 'draw' : 'win', title: title,
              sub: reason, reward: null, game: widget.game, mode: 'local', level: widget.level, timeMs: widget.timeMs,
              winnerTop: outcome == 'black')));
      return;
    }
    final myColor = (widget.mode == 'ai' || iAmWhite) ? 'white' : 'black';
    if (isLan) {
      final r = outcome == 'draw' ? 'draw' : (outcome == myColor ? 'win' : 'loss');
      await soundDone;
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (_) => ResultScreen(
                kind: r,
                title: r == 'win' ? 'G\u2018alaba!' : (r == 'loss' ? 'Mag\u2018lubiyat' : 'Durang'),
                sub: reason,
                reward: null,
                game: widget.game,
                mode: 'lan',
                timeMs: widget.timeMs,
              )));
      return;
    }
    final res = outcome == 'draw' ? 'draw' : (outcome == myColor ? 'win' : 'loss');
    Reward? reward;
    try {
      reward = await UserService.record(
        uid: uid, game: widget.game, result: res, mode: widget.mode,
        oppRating: oppRating, oppName: oppName, level: widget.level).timeout(const Duration(seconds: 6));
    } catch (_) {}
    await soundDone;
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
              timeMs: widget.timeMs,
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
    if (isLan) widget.lan!.send({'t': 'resign'});
    _finish(winner, 'Taslim bo\u2018ldi');
  }

  Future<void> _onBack() async {
    if (ended) { Navigator.pop(context); return; }
    if (isLan) {
      if (await _confirm('Chiqish', 'Chiqsangiz, taslim bo\u2018lgan hisoblanasiz.')) {
        widget.lan!.send({'t': 'resign'});
        _finish(iAmWhite ? 'black' : 'white', 'Taslim bo\u2018ldi');
      }
      return;
    }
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
          if (!online && !isLan)
            ListTile(
              leading: const Icon(Icons.refresh_rounded),
              title: const Text('Yangi o\u2018yin'),
              onTap: () {
                Navigator.pop(c);
                Navigator.pushReplacement(context, MaterialPageRoute(
                    builder: (_) => GameScreen(game: widget.game, mode: widget.mode, level: widget.level, timeMs: widget.timeMs)));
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
    if (isLan) {
      chatOpen = true;
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: C.card,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (c) => _LanChatSheet(msgs: lanChat, tick: lanChatTick, onSend: _lanSay),
      ).whenComplete(() => chatOpen = false);
      return;
    }
    if (!online) { toast(context, 'Chat faqat online yoki hotspot o\u2018yinda mavjud'); return; }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => _ChatSheet(code: widget.room!, name: myName),
    );
  }

  String _fmt(int ms) {
    if (untimed) return '\u221E';
    final s = (ms < 0 ? 0 : ms) ~/ 1000;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Widget _bar(String name, int? rating, int ms, bool white, bool active,
      {Map<String, dynamic>? user, String? uid}) {
    final low = active && ms <= 30000;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: active
              ? [C.top, C.card]
              : [C.card, C.deep],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: active ? C.muted : C.line, width: active ? 1.4 : 1),
        boxShadow: active
            ? [BoxShadow(color: C.ink.withOpacity(.18), blurRadius: 14)]
            : null,
      ),
      child: Row(children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: uid == null ? null : () => openPlayer(context, uid),
            child: Row(children: [
        Avatar(name, size: 42, frame: user?['frame']),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: ShopService.of('name', user?['nameColor'])?.c1 ?? C.ink)),
            const SizedBox(height: 2),
            Row(children: [
              Container(
                width: 12, height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: white ? ginfo.firstColor : ginfo.secondColor,
                  border: Border.all(color: white ? Colors.black54 : C.soft, width: 1.2),
                ),
              ),
              const SizedBox(width: 6),
              Text(rating == null ? (white ? ginfo.firstName : ginfo.secondName) : '$rating',
                  style: TextStyle(color: C.gold, fontSize: 12, fontWeight: FontWeight.w600)),
              if (user?['clanId'] is String && (user!['clanId'] as String).isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(child: ClanTag(user!['clanId'], tag: user!['clanTag'], tappable: false, maxNameWidth: 70)),
              ],
            ]),
            if (user != null)
              Text('@${user['username'] ?? ''} \u00B7 ID #${user['pid'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: C.muted, fontSize: 11)),
          ]),
        ),
            ]),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: low ? C.red : (active ? C.ink : C.card2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(_fmt(ms),
              style: TextStyle(
                fontSize: 21, fontWeight: FontWeight.w800,
                color: low ? C.ink : (active ? C.onInk : C.soft),
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final flip = (online || isLan) && !iAmWhite;
    final topWhite = flip;
    final noRating = widget.mode == 'local' || isLan;
    final topName = widget.mode == 'local' ? ginfo.secondName : oppName;
    final botName = widget.mode == 'local' ? ginfo.firstName : myName;
    final topRating = noRating ? null : oppRating;
    final botRating = noRating ? null : myRating;
    final waiting = online && room?['status'] == 'waiting';
    final must = _mustFrom;
    return PopScope(
      canPop: false,
      onPopInvoked: (p) { if (!p) _onBack(); },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(children: [
              _bar(topName, topRating, topWhite ? wMs : bMs, topWhite,
                  !ended && engine.whiteToMove == topWhite,
                  user: online ? oppUser : null, uid: online ? oppUid : null),
              SizedBox(
                height: 30,
                child: Center(
                  child: AnimatedOpacity(
                    opacity: ((widget.mode != 'local' || must.isNotEmpty) && canInteract) ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: must.isNotEmpty
                        ? const Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFFFB020)),
                            SizedBox(width: 4),
                            Text('Olish majburiy!',
                                style: TextStyle(color: Color(0xFFFFB020), fontSize: 15, fontWeight: FontWeight.w800)),
                          ])
                        : Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.bolt_rounded, size: 18, color: C.green),
                            SizedBox(width: 4),
                            Text('Yurish sizniki!',
                                style: TextStyle(color: C.green, fontSize: 15, fontWeight: FontWeight.w800)),
                          ]),
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(builder: (context, bc) => OverflowBox(
                  // taxta yon chekkalarga 14px dan 4px gacha yaqinlashadi (+20px kengroq)
                  maxWidth: bc.maxWidth + 20,
                  maxHeight: bc.maxHeight,
                  child: Center(
                  child: AspectRatio(
                    aspectRatio: engine is PlaceEngine
                        ? (engine as PlaceEngine).cols / (engine as PlaceEngine).rows
                        : 1,
                    child: Stack(children: [
                      if (engine is PlaceEngine)
                        PlaceBoardView(
                          engine: engine as PlaceEngine,
                          game: widget.game,
                          hints: (widget.game == 'reversi' && canInteract) ? engine.legalMoves() : const [],
                          onTap: _tap)
                      else
                        BoardView(
                          engine: engine, game: widget.game, flip: flip,
                          selected: sel, targets: targets, onTap: _tap, mustFrom: must,
                          mineWhite: (online || isLan) ? iAmWhite : true),
                      if (waiting)
                        Positioned.fill(child: Container(
                          color: Colors.black54, alignment: Alignment.center,
                          child: const Text('Raqib kutilmoqda...'))),
                    ]),
                  ),
                ),
                )),
              ),
              const SizedBox(height: 10),
              _bar(botName, botRating, topWhite ? bMs : wMs, !topWhite,
                  !ended && engine.whiteToMove == !topWhite,
                  user: online ? meUser : null, uid: online ? uid : null),
              const SizedBox(height: 12),
              Row(children: [
                if (_offline || isLan) ...[
                  _action(Icons.undo_rounded, 'Qaytarish', isLan ? _lanUndoRequest : _undo,
                      color: _canUndo ? null : C.soft.withOpacity(.4)),
                  const SizedBox(width: 10),
                ],
                _action(Icons.chat_bubble_outline_rounded, 'Chat', _chat),
                const SizedBox(width: 10),
                _action(Icons.flag_outlined, 'Taslim bo\u2018lish', _resign, color: C.red),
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
                Icon(ic, size: 22, color: color ?? C.ink),
                const SizedBox(height: 3),
                Text(t, style: TextStyle(fontSize: 12, color: color ?? C.soft)),
              ]),
            ),
          ),
        ),
      );
}

class _LanMsg {
  final bool mine;
  final String text;
  const _LanMsg(this.mine, this.text);
}

class _LanChatSheet extends StatefulWidget {
  final List<_LanMsg> msgs;
  final ValueNotifier<int> tick;
  final void Function(String) onSend;
  const _LanChatSheet({required this.msgs, required this.tick, required this.onSend});
  @override
  State<_LanChatSheet> createState() => _LanChatSheetState();
}

class _LanChatSheetState extends State<_LanChatSheet> {
  final ctrl = TextEditingController();

  void _send() {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();
    widget.onSend(t);
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .55,
        child: Column(children: [
          const SizedBox(height: 12),
          const Text('Chat', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          Divider(color: C.line),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: widget.tick,
              builder: (c, _, __) {
                final list = widget.msgs;
                if (list.isEmpty) {
                  return Center(child: Text('Xabarlar yo\u2018q', style: TextStyle(color: C.muted)));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: list.length,
                  itemBuilder: (c, i) {
                    final d = list[i];
                    return Align(
                      alignment: d.mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: d.mine ? C.ink : C.card2,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(d.text, style: TextStyle(color: d.mine ? C.onInk : C.ink)),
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
                    hintText: tr('Xabar yozing...'),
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
          Divider(color: C.line),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: RoomService.chat(widget.code),
              builder: (c, s) {
                final docs = s.data?.docs ?? [];
                if (docs.isEmpty) {
                  return Center(child: Text('Xabarlar yo\u2018q', style: TextStyle(color: C.muted)));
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
                          color: mine ? C.ink : C.card2,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(d['text'] ?? '',
                            style: TextStyle(color: mine ? C.onInk : C.ink)),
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
                    hintText: tr('Xabar yozing...'),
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
