import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../game/billiard_engine.dart';
import '../i18n.dart';
import '../services/auth_service.dart';
import '../services/lan_service.dart';
import '../services/room_service.dart';
import '../services/sfx.dart';
import '../services/user_service.dart';
import '../theme.dart' show toast;

/// Billiard (yengil versiya, 9 shar) — gorizontal 16:9 ekran.
/// Butun o'yin 1600x900 mantiqiy maydonda chiziladi va ekranga sig'dirib kattalashtiriladi.

const double _cw = 1600, _ch = 900;
const double _fx = 80, _fy = 170; // o'yin yuzasining chap-yuqori burchagi
const double _rail = 50; // yog'och bort qalinligi

const _ballColors = <Color>[
  Color(0xFFF5F5F0), // 0 — oq shar
  Color(0xFFF6C318), // 1
  Color(0xFF1E5BC6), // 2
  Color(0xFFD7263D), // 3
  Color(0xFF6A3FA0), // 4
  Color(0xFFF57C00), // 5
  Color(0xFF1B8A4B), // 6
  Color(0xFF8B1E2D), // 7
  Color(0xFF151515), // 8
  Color(0xFFF6C318), // 9 (yo'l-yo'l)
];

const _gold = Color(0xFFE2B454);

class BilliardScreen extends StatefulWidget {
  /// 'offline' (kompyuter / ikki kishi), 'lan' (hotspot) yoki 'online'
  final String mode;
  final LanConn? lan; // mode == 'lan'
  final bool lanHost; // hotspotda xona egasi (1-o'yinchi, birinchi zarba)
  final String? room; // mode == 'online'
  final String? oppName;
  const BilliardScreen({super.key, this.mode = 'offline', this.lan, this.lanHost = false, this.room, this.oppName});
  @override
  State<BilliardScreen> createState() => _BilliardScreenState();
}

class _BilliardScreenState extends State<BilliardScreen> with SingleTickerProviderStateMixin {
  static const double _step = 1 / 240;

  final eng = BilliardEngine();
  final _rnd = math.Random();
  final _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker;
  late final List<TextPainter> nums;
  Duration _last = Duration.zero;
  double _acc = 0;
  int _lastSnd = 0;

  bool started = false, vsAi = true, rolling = false, placing = false, over = false;
  bool _aiBusy = false;
  int turn = 0;
  int? winner;
  double aim = 0, power = .65;
  String msg = '';

  // ---- tarmoq (hotspot / online) ----
  // Tomonlar: 0 = xona egasi (birinchi zarba), 1 = qo'shilgan o'yinchi.
  // Zarbani zarba beruvchi hisoblaydi; raqib zarbani o'z ekranida animatsiya qiladi,
  // oxirida esa zarba beruvchining aniq natijasi (sharlar joyi, navbat, xato) qo'llanadi.
  bool get isLan => widget.mode == 'lan' && widget.lan != null;
  bool get isOnline => widget.mode == 'online' && widget.room != null;
  bool get net => isLan || isOnline;
  int mySide = 0;
  String myName = 'Siz', oppName = 'Raqib';
  int oppRating = 1200;
  bool _sideKnown = false, _recorded = false;
  String rewardText = '';
  StreamSubscription? _roomSub;
  int _seen = 0, _evNo = 0;
  bool _remote = false, _remoteSettled = false;

  // ---- zarba animatsiyasi (kiy oldinga otiladi, so'ng shar uchadi) ----
  bool _striking = false;
  double _strikeT = 0, _strikeDur = .2, _strikeSpeed = 0;
  ui.Picture? _tablePic; // statik stol (bort, movut, cho'ntaklar) bir marta chizilib keshlanadi
  Map<String, dynamic>? _pendingState;
  Timer? _forceTimer;

  bool get humanTurn => net ? (started && turn == mySide) : (!vsAi || turn == 0);
  bool get showAim => started && !over && !rolling && (!net || turn == mySide);

  String _name(int i) {
    if (net) return i == mySide ? myName : oppName;
    return vsAi ? (i == 0 ? 'Siz' : 'Kompyuter') : (i == 0 ? '1-o‘yinchi' : '2-o‘yinchi');
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    nums = [
      for (int i = 0; i <= 9; i++)
        TextPainter(
          text: TextSpan(
              text: '$i',
              style: const TextStyle(color: Color(0xFF111111), fontSize: 15, fontWeight: FontWeight.w900)),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    _ticker = createTicker(_onTick);
    eng.onHit = (strength) {
      if (strength < 80) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastSnd < 70) return;
      _lastSnd = now;
      Sfx.move();
    };
    eng.onPot = () => Sfx.capture();
    _resetAim();
    if (net) _initNet();
  }

  @override
  void dispose() {
    _tablePic?.dispose();
    _forceTimer?.cancel();
    _roomSub?.cancel();
    if (isLan) {
      widget.lan!.onMessage = null;
      widget.lan!.onClosed = null;
      widget.lan!.close();
    }
    _ticker.dispose();
    _repaint.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  // ---------------------------------------------------------------- o'yin oqimi

  void _start(bool ai) {
    eng.reset();
    vsAi = ai;
    started = true;
    over = false;
    winner = null;
    rolling = false;
    placing = false;
    turn = 0;
    power = .65;
    _aiBusy = false;
    msg = 'Navbat: ${_name(0)}';
    _resetAim();
    setState(() {});
    _repaint.value++;
  }

  void _resetAim() {
    final t = eng.ball(eng.lowest);
    if (t != null) aim = math.atan2(t.y - eng.cue.y, t.x - eng.cue.x);
  }

  void _shoot({double? speed}) {
    if (!started || over || rolling) return;
    if (net && turn != mySide) return;
    final sp = speed ?? (250 + power * 2050);
    if (net) {
      _send({'t': 'bshot', 'a': aim, 's': sp, 'cx': eng.cue.x, 'cy': eng.cue.y});
    }
    _remote = false;
    _beginStrike(sp);
    setState(() {});
  }

  /// Kiy zarbasi animatsiyasini boshlaydi; tugagach (_onTick) shar uchadi.
  void _beginStrike(double sp) {
    _strikeSpeed = sp;
    _strikeT = 0;
    _strikeDur = .26 - power * .10;
    _striking = true;
    rolling = true;
    _last = Duration.zero;
    _acc = 0;
    if (!_ticker.isActive) _ticker.start();
  }

  void _onTick(Duration el) {
    final dt = math.min(0.05, (el - _last).inMicroseconds / 1e6);
    _last = el;
    if (_striking) {
      _strikeT += dt;
      if (_strikeT < _strikeDur) {
        _repaint.value++;
        return;
      }
      _striking = false;
      Sfx.move();
      eng.shoot(aim, _strikeSpeed);
    }
    _acc += dt;
    while (_acc >= _step) {
      eng.step(_step);
      _acc -= _step;
    }
    _repaint.value++;
    if (!eng.anyMoving) {
      _ticker.stop();
      if (_remote) {
        _remoteSettled = true; // raqibning zarbasi tugadi — uning aniq natijasini kutamiz
        _tryApplyRemote();
      } else {
        _settled();
      }
    }
  }

  void _settled() {
    rolling = false;
    final r = eng.resolve();
    final who = turn;
    if (r.win) {
      over = true;
      winner = who;
      msg = 'Yutdi: ${_name(who)}';
      if (net) {
        _sendState(who, null, true);
        _onGameOver();
      }
      setState(() {});
      _repaint.value++;
      return;
    }
    if (r.foul != null) {
      turn = 1 - who;
      placing = true;
      eng.prepareBallInHand();
    } else if (r.potted.isNotEmpty) {
      // navbat o'sha o'yinchida qoladi
    } else {
      turn = 1 - who;
    }
    msg = _turnMsg(who, r.foul, r.potted.isNotEmpty);
    if (net) _sendState(who, r.foul, r.potted.isNotEmpty);
    _resetAim();
    setState(() {});
    _repaint.value++;
    _maybeAi();
  }

  String _turnMsg(int who, String? foul, bool potted) {
    if (foul != null) {
      final tail = (net && turn != mySide) ? '' : '. Oq sharni qo‘ying';
      return 'Xato: $foul. Navbat: ${_name(turn)}$tail';
    }
    if (potted) return 'Zo‘r! Navbat yana: ${_name(who)}';
    return 'Navbat: ${_name(turn)}';
  }

  void _maybeAi() {
    if (!vsAi || turn != 1 || over || _aiBusy) return;
    _aiBusy = true;
    _aiMove();
  }

  Future<void> _aiMove() async {
    try {
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted || over) return;
      if (placing) {
        eng.aiPlaceCue(_rnd);
        placing = false;
        _repaint.value++;
        await Future.delayed(const Duration(milliseconds: 500));
        if (!mounted || over) return;
      }
      final plan = eng.planShot(_rnd);
      aim = plan.angle;
      power = math.max(.05, math.min(1.0, (plan.speed - 250) / 2050));
      setState(() {});
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted || over) return;
      _shoot(speed: plan.speed);
    } finally {
      _aiBusy = false;
    }
  }

  void _confirmPlace() {
    placing = false;
    _resetAim();
    setState(() {});
    _repaint.value++;
  }

  // ---------------------------------------------------------------- tarmoq

  void _initNet() {
    myName = (AuthService.user?.displayName?.trim().isNotEmpty ?? false) ? AuthService.user!.displayName!.trim() : 'Siz';
    if (isLan) {
      mySide = widget.lanHost ? 0 : 1;
      oppName = widget.oppName ?? 'Raqib';
      _sideKnown = true;
      final c = widget.lan!;
      c.onMessage = _onNetMsg;
      c.onClosed = _onLanClosed;
      c.startKeepAlive();
      if (mySide == 0) {
        eng.reset();
        _startNet();
        _send({'t': 'binit', 'b': _balls()});
      }
    } else {
      _roomSub = RoomService.watch(widget.room!).listen(_onRoom);
    }
  }

  void _startNet() {
    vsAi = false;
    started = true;
    over = false;
    winner = null;
    rolling = false;
    placing = false;
    turn = 0;
    power = .65;
    msg = 'Navbat: ${_name(0)}';
    _resetAim();
    if (mounted) setState(() {});
    _repaint.value++;
  }

  void _send(Map<String, dynamic> m) {
    m['p'] = mySide;
    if (isLan) {
      widget.lan!.send(m);
    } else if (isOnline) {
      m['k'] = ++_evNo; // arrayUnion bir xil matnlarni qo'shmasligi uchun
      RoomService.pushEvent(widget.room!, jsonEncode(m));
    }
  }

  List<List<num>> _balls() => [
        for (final b in eng.balls)
          [b.n, double.parse(b.x.toStringAsFixed(2)), double.parse(b.y.toStringAsFixed(2)), b.potted ? 1 : 0]
      ];

  void _applyBalls(dynamic list) {
    if (list is! List) return;
    for (final e in list) {
      if (e is! List || e.length < 4) continue;
      final b = eng.ball((e[0] as num).toInt());
      if (b == null) continue;
      b.x = (e[1] as num).toDouble();
      b.y = (e[2] as num).toDouble();
      b.vx = 0;
      b.vy = 0;
      b.potted = (e[3] as num) != 0;
    }
    eng.cuePotted = false;
    eng.pottedNow.clear();
  }

  void _sendState(int who, String? foul, bool potted) {
    _send({
      't': 'bstate',
      'b': _balls(),
      'turn': turn,
      'placing': placing,
      'who': who,
      'foul': foul,
      'pot': potted,
      'over': over,
      'win': winner,
    });
  }

  void _onNetMsg(Map<String, dynamic> m) {
    if (!mounted) return;
    switch (m['t']) {
      case 'binit':
        if (started) return;
        _applyBalls(m['b']);
        _startNet();
        break;
      case 'bshot':
        _remoteShot(m);
        break;
      case 'bstate':
        _pendingState = m;
        _tryApplyRemote();
        break;
      case 'bresign':
        _opponentGone('Raqib taslim bo‘ldi');
        break;
    }
  }

  void _remoteShot(Map<String, dynamic> m) {
    if (!started || over) return;
    final c = eng.cue;
    c.potted = false;
    c.vx = 0;
    c.vy = 0;
    c.x = (m['cx'] as num).toDouble();
    c.y = (m['cy'] as num).toDouble();
    aim = (m['a'] as num).toDouble();
    final sp = (m['s'] as num).toDouble();
    power = math.max(.05, math.min(1.0, (sp - 250) / 2050));
    placing = false;
    _remote = true;
    _remoteSettled = false;
    _beginStrike(sp);
    setState(() {});
  }

  /// Raqib zarbasining animatsiyasi tugagan va uning natijasi kelgan bo'lsa — qo'llaydi.
  void _tryApplyRemote() {
    final st = _pendingState;
    if (st == null) return;
    if (_remote && !_remoteSettled) {
      // animatsiya hali davom etmoqda; juda uzoq cho'zilsa majburan yakunlaymiz
      _forceTimer ??= Timer(const Duration(seconds: 4), () {
        _forceTimer = null;
        if (_pendingState != null && _remote) {
          if (_ticker.isActive) _ticker.stop();
    _striking = false;
          _remoteSettled = true;
          _tryApplyRemote();
        }
      });
      return;
    }
    _forceTimer?.cancel();
    _forceTimer = null;
    _pendingState = null;
    _remote = false;
    _remoteSettled = false;
    if (_ticker.isActive) _ticker.stop();
    _striking = false;
    _applyBalls(st['b']);
    rolling = false;
    turn = (st['turn'] as num).toInt();
    placing = st['placing'] == true;
    final who = (st['who'] as num?)?.toInt() ?? (1 - turn);
    if (st['over'] == true) {
      over = true;
      winner = (st['win'] as num?)?.toInt() ?? who;
      msg = 'Yutdi: ${_name(winner!)}';
      _onGameOver();
    } else {
      msg = _turnMsg(who, st['foul'] as String?, st['pot'] == true);
    }
    _resetAim();
    setState(() {});
    _repaint.value++;
  }

  void _onRoom(DocumentSnapshot<Map<String, dynamic>> snap) {
    final d = snap.data();
    if (d == null || !mounted) return;
    if (!_sideKnown) {
      if (d['status'] != 'playing' && d['status'] != 'finished') return;
      _sideKnown = true;
      final uid = AuthService.user?.uid;
      mySide = d['wUid'] == uid ? 0 : 1;
      final mn = (mySide == 0 ? d['wName'] : d['bName'])?.toString();
      final on = (mySide == 0 ? d['bName'] : d['wName'])?.toString();
      if (mn != null && mn.isNotEmpty) myName = mn;
      oppName = (on != null && on.isNotEmpty) ? on : 'Raqib';
      oppRating = ((mySide == 0 ? d['bRating'] : d['wRating']) as num?)?.toInt() ?? 1200;
      if (mySide == 0) {
        eng.reset();
        _startNet();
        _send({'t': 'binit', 'b': _balls()});
      }
      setState(() {});
    }
    final moves = List<String>.from(d['moves'] ?? const []);
    while (_seen < moves.length) {
      final raw = moves[_seen++];
      try {
        final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        if ((m['p'] as num?)?.toInt() == mySide) continue; // o'zimning hodisam
        _onNetMsg(m);
      } catch (_) {}
    }
    if (d['status'] == 'finished' && d['reason'] == 'resign' && started && !over) {
      final w = d['winner'];
      final winSide = w == 'white' ? 0 : (w == 'black' ? 1 : null);
      if (winSide == mySide) _opponentGone('Raqib taslim bo‘ldi');
    }
  }

  void _onLanClosed() {
    if (!mounted) return;
    if (!started) {
      toast(context, 'Ulanish uzildi');
      Navigator.maybePop(context);
      return;
    }
    _opponentGone('Raqib bilan aloqa uzildi');
  }

  void _opponentGone(String text) {
    if (over || !started) return;
    over = true;
    rolling = false;
    winner = mySide;
    msg = text;
    if (_ticker.isActive) _ticker.stop();
    _striking = false;
    _onGameOver();
    setState(() {});
    _repaint.value++;
  }

  void _onGameOver() {
    if (!net) return;
    Sfx.end();
    if (isOnline) {
      RoomService.finish(widget.room!, winner == 0 ? 'white' : 'black', 'normal');
      _record(winner == mySide);
    }
  }

  Future<void> _record(bool win) async {
    if (_recorded || !isOnline) return;
    _recorded = true;
    final uid = AuthService.user?.uid;
    if (uid == null) return;
    try {
      final rw = await UserService.record(
        uid: uid,
        game: 'billiard',
        result: win ? 'win' : 'loss',
        mode: 'online',
        oppRating: oppRating,
        oppName: oppName,
      ).timeout(const Duration(seconds: 6));
      final parts = <String>[];
      if (rw.coins > 0) parts.add('+${rw.coins} tanga');
      if (rw.stars > 0) parts.add('+${rw.stars} ⭐');
      if (rw.delta != 0) parts.add('reyting ${rw.delta > 0 ? '+' : ''}${rw.delta}');
      rewardText = parts.join('  ·  ');
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _back() async {
    if (net && started && !over) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Taslim bo‘lasizmi?'),
          content: const Text('O‘yin tugaydi va mag‘lub hisoblanasiz.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Yo‘q')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ha')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      over = true;
      winner = 1 - mySide;
      if (_ticker.isActive) _ticker.stop();
    _striking = false;
      if (isLan) _send({'t': 'bresign'});
      if (isOnline) {
        RoomService.finish(widget.room!, mySide == 0 ? 'black' : 'white', 'resign');
        _record(false);
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------- kiritish

  void _touch(Offset lp) {
    if (!started || over || rolling || !humanTurn) return;
    final x = lp.dx - _rail, y = lp.dy - _rail;
    if (placing) {
      const r = BilliardEngine.r;
      final nx = math.max(r, math.min(BilliardEngine.w - r, x));
      final ny = math.max(r, math.min(BilliardEngine.h - r, y));
      if (eng.canPlace(nx, ny, eng.cue)) {
        eng.cue.x = nx;
        eng.cue.y = ny;
      }
    } else {
      final dx = x - eng.cue.x, dy = y - eng.cue.y;
      if (dx * dx + dy * dy > 25) aim = math.atan2(dy, dx);
    }
    _repaint.value++;
  }

  void _setPower(double dy, double hgt) {
    if (!started || over || rolling || !humanTurn || placing) return;
    setState(() => power = math.max(0.05, math.min(1.0, 1 - dy / hgt)));
    _repaint.value++;
  }

  // ---------------------------------------------------------------- vidjetlar

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !(net && started && !over),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF0C0D10),
      body: SafeArea(
        child: SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: _cw,
              height: _ch,
              child: Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _TablePainter(this))),
                _touchLayer(),
                ..._hud(),
                ..._panel(),
                if (!started) (net ? _waitCard() : _menu()),
                if (over) _result(),
                _backButton(),
              ]),
            ),
          ),
        ),
      ),
    ));
  }

  Widget _touchLayer() => Positioned(
        left: _fx - _rail,
        top: _fy - _rail,
        width: BilliardEngine.w + 2 * _rail,
        height: BilliardEngine.h + 2 * _rail,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => _touch(d.localPosition),
          onPanUpdate: (d) => _touch(d.localPosition),
          child: const SizedBox.expand(),
        ),
      );

  Widget _backButton() => Positioned(
        left: 24,
        top: 24,
        width: 76,
        height: 76,
        child: GestureDetector(
          onTap: _back,
          child: Container(
            decoration: const BoxDecoration(color: Colors.white12, shape: BoxShape.circle),
            child: const Icon(Icons.arrow_back_rounded, size: 44, color: Colors.white),
          ),
        ),
      );

  Widget _chip(int i, double left) {
    final on = turn == i && started && !over;
    return Positioned(
      left: left,
      top: 28,
      width: 560,
      height: 76,
      child: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(on ? .10 : .04),
          borderRadius: BorderRadius.circular(38),
          border: Border.all(color: on ? _gold : Colors.white12, width: on ? 3 : 1.5),
        ),
        child: Row(children: [
          Icon(vsAi && i == 1 ? Icons.smart_toy_rounded : Icons.person_rounded, size: 40, color: Colors.white),
          const SizedBox(width: 14),
          Expanded(
            child: Text(_name(i),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
          ),
          if (on) const Icon(Icons.circle, size: 18, color: _gold),
        ]),
      ),
    );
  }

  List<Widget> _hud() => [
        _chip(net ? mySide : 0, 120),
        _chip(net ? 1 - mySide : 1, 700),
        Positioned(
          left: 560,
          top: 814,
          width: 770,
          height: 82,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(msg,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(color: Colors.white70, fontSize: 24, fontWeight: FontWeight.w600)),
              if (started && placing && humanTurn && !over)
                const Text('Oq sharni sudrab qo‘ying, so‘ng «Tayyor» ni bosing',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: _gold, fontSize: 22, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ];

  List<Widget> _panel() {
    const barTop = 190.0, barH = 450.0;
    final enabled = started && !over && !rolling && humanTurn;
    return [
      Positioned(
        left: 1350,
        top: 120,
        width: 240,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('Kuch', style: TextStyle(color: Colors.white70, fontSize: 30, fontWeight: FontWeight.w700)),
          const SizedBox(width: 12),
          Text('${(power * 100).round()}%',
              style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
        ]),
      ),
      Positioned(
        left: 1430,
        top: barTop,
        width: 80,
        height: barH,
        child: Opacity(
          opacity: enabled && !placing ? 1 : .35,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _setPower(d.localPosition.dy, barH),
            onVerticalDragStart: (d) => _setPower(d.localPosition.dy, barH),
            onVerticalDragUpdate: (d) => _setPower(d.localPosition.dy, barH),
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(40),
                  gradient: const LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0xFF3DDC84), Color(0xFFFFD54F), Color(0xFFFF5252)],
                  ),
                  border: Border.all(color: Colors.white24, width: 3),
                ),
              ),
              Positioned(
                left: -8,
                right: -8,
                top: (1 - power) * (barH - 26),
                height: 26,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
      Positioned(
        left: 1370,
        top: 690,
        width: 200,
        height: 110,
        child: GestureDetector(
          onTap: enabled
              ? () {
                  if (placing) {
                    _confirmPlace();
                  } else {
                    _shoot();
                  }
                }
              : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: enabled ? (placing ? const Color(0xFF3DDC84) : _gold) : Colors.white12,
              borderRadius: BorderRadius.circular(55),
            ),
            child: Text(placing ? 'Tayyor' : 'Zarba',
                style: TextStyle(
                    color: enabled ? Colors.black : Colors.white38, fontSize: 40, fontWeight: FontWeight.w900)),
          ),
        ),
      ),
    ];
  }

  Widget _bigBtn(String label, IconData icon, VoidCallback onTap, {bool dark = false}) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          height: 92,
          decoration: BoxDecoration(
            color: dark ? Colors.white12 : const Color(0xFFE9E7E2),
            borderRadius: BorderRadius.circular(46),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 44, color: dark ? Colors.white : const Color(0xFF111215)),
            const SizedBox(width: 16),
            Text(label,
                style: TextStyle(
                    fontSize: 34, fontWeight: FontWeight.w800, color: dark ? Colors.white : const Color(0xFF111215))),
          ]),
        ),
      );

  Widget _overlayCard(List<Widget> children) => Positioned.fill(
        child: Container(
          color: Colors.black.withOpacity(.72),
          alignment: Alignment.center,
          child: Container(
            width: 760,
            padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(
              color: const Color(0xFF191B20),
              borderRadius: BorderRadius.circular(40),
              border: Border.all(color: Colors.white12, width: 2),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      );

  Widget _menu() => _overlayCard([
        const Text('Billiard', style: TextStyle(color: Colors.white, fontSize: 64, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        const Text('Yengil versiya · 9 shar', style: TextStyle(color: Colors.white60, fontSize: 28)),
        const SizedBox(height: 18),
        const Text('Eng kichik raqamli sharga birinchi uring. 9-sharni cho‘ntakka tushirgan yutadi.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 26)),
        const SizedBox(height: 30),
        _bigBtn('Kompyuterga qarshi', Icons.smart_toy_rounded, () => _start(true)),
        const SizedBox(height: 16),
        _bigBtn('Ikki kishi', Icons.groups_rounded, () => _start(false), dark: true),
      ]);

  Widget _waitCard() => _overlayCard([
        const Text('Billiard', style: TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w900)),
        const SizedBox(height: 30),
        const SizedBox(width: 70, height: 70, child: CircularProgressIndicator(strokeWidth: 6, color: _gold)),
        const SizedBox(height: 26),
        const Text('Raqib bilan ulanmoqda...', style: TextStyle(color: Colors.white70, fontSize: 30)),
        const SizedBox(height: 30),
        _bigBtn('Chiqish', Icons.logout_rounded, _back, dark: true),
      ]);

  Widget _result() {
    final iWon = net && winner == mySide;
    return _overlayCard([
      Icon(Icons.emoji_events_rounded, size: 90, color: (!net || iWon) ? _gold : Colors.white38),
      const SizedBox(height: 10),
      Text(net ? (iWon ? 'G‘alaba!' : 'Mag‘lubiyat') : msg,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 50, fontWeight: FontWeight.w900)),
      if (net) ...[
        const SizedBox(height: 8),
        Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 28)),
      ],
      if (rewardText.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(rewardText,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _gold, fontSize: 30, fontWeight: FontWeight.w800)),
      ],
      const SizedBox(height: 30),
      if (!net) ...[
        _bigBtn('Qayta o‘ynash', Icons.replay_rounded, () => _start(vsAi)),
        const SizedBox(height: 16),
      ],
      _bigBtn('Chiqish', Icons.logout_rounded, () => Navigator.of(context).pop(), dark: true),
    ]);
  }
}

// -------------------------------------------------------------------- chizish

class _TablePainter extends CustomPainter {
  final _BilliardScreenState s;
  _TablePainter(this.s) : super(repaint: s._repaint);

  BilliardEngine get e => s.eng;
  Offset _p(double x, double y) => Offset(_fx + x, _fy + y);

  ui.Picture _recordTable() {
    final rec = ui.PictureRecorder();
    _drawTable(Canvas(rec));
    return rec.endRecording();
  }

  @override
  void paint(Canvas c, Size size) {
    const w = BilliardEngine.w, h = BilliardEngine.h, r = BilliardEngine.r;
    final field = Rect.fromLTWH(_fx, _fy, w, h);
    c.drawPicture(s._tablePic ??= _recordTable());
    _drawDynamic(c, field, w, h, r);
  }

  /// Statik qism: yog'och bort, movut (to'qima bilan), cho'ntaklar, olmoslar
  void _drawTable(Canvas c) {
    const w = BilliardEngine.w, h = BilliardEngine.h;
    final field = Rect.fromLTWH(_fx, _fy, w, h);
    final outer = RRect.fromRectAndRadius(field.inflate(_rail), const Radius.circular(40));

    // yog'och bort
    c.drawRRect(outer.shift(const Offset(0, 10)), Paint()..color = Colors.black45);
    const wood = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF6B4226), Color(0xFF3E2414)],
    );
    c.drawRRect(outer, Paint()..shader = wood.createShader(outer.outerRect));
    c.drawRRect(
        RRect.fromRectAndRadius(field.inflate(_rail - 10), const Radius.circular(26)),
        Paint()..color = const Color(0xFF2A190D));

    // movut: bort va o'yin yuzasi
    c.drawRect(field.inflate(14), Paint()..color = const Color(0xFF0A5436));
    c.drawRect(
        field,
        Paint()
          ..shader = const RadialGradient(
            radius: .95,
            colors: [Color(0xFF17935C), Color(0xFF0F7A4D), Color(0xFF0A5E3B)],
            stops: [0.0, .6, 1.0],
          ).createShader(field));
    // movut to'qimasi (bir marta chiziladi, keshlanadi)
    final nz = math.Random(11);
    final dot = Paint();
    for (int i = 0; i < 2800; i++) {
      dot.color = (i.isEven ? Colors.white : Colors.black).withOpacity(0.03 + nz.nextDouble() * 0.035);
      c.drawRect(Rect.fromLTWH(_fx + nz.nextDouble() * w, _fy + nz.nextDouble() * h, 2, 2), dot);
    }
    // bort ostidagi ichki soya
    c.save();
    c.clipRect(field);
    c.drawRect(
        field,
        Paint()
          ..color = Colors.black.withOpacity(.38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 28
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    c.restore();

    // chiziqlar va nuqtalar
    final line = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2;
    c.drawLine(_p(BilliardEngine.headX, 0), _p(BilliardEngine.headX, h), line);
    c.drawCircle(_p(BilliardEngine.footX, BilliardEngine.midY), 4, Paint()..color = Colors.white38);

    // cho'ntaklar
    for (final p in BilliardEngine.pockets) {
      final o = _p(p.x, p.y);
      c.drawCircle(
          o,
          p.r * 1.55,
          Paint()
            ..shader = RadialGradient(colors: [Colors.black.withOpacity(.55), Colors.black.withOpacity(0)])
                .createShader(Rect.fromCircle(center: o, radius: p.r * 1.55)));
      c.drawCircle(o, p.r * 1.0, Paint()..color = const Color(0xFFB08D57));
      c.drawCircle(o, p.r * 0.88, Paint()..color = const Color(0xFF050505));
    }

    // bort ustidagi "olmoslar"
    final dp = Paint()..color = const Color(0xFFD9C79A);
    for (int i = 1; i < 8; i++) {
      if (i == 4) continue;
      final x = _fx + w * i / 8;
      c.drawCircle(Offset(x, _fy - 32), 4.5, dp);
      c.drawCircle(Offset(x, _fy + h + 32), 4.5, dp);
    }
    for (int i = 1; i < 4; i++) {
      final y = _fy + h * i / 4;
      c.drawCircle(Offset(_fx - 32, y), 4.5, dp);
      c.drawCircle(Offset(_fx + w + 32, y), 4.5, dp);
    }

  }

  /// Dinamik qism: sharlar, mo'ljal, kiy, pastdagi sharlar qatori
  void _drawDynamic(Canvas c, Rect field, double w, double h, double r) {
    // sharlar
    for (final b in e.balls) {
      if (b.potted) continue;
      final o = _p(b.x, b.y);
      c.drawCircle(o + const Offset(3, 4), r, Paint()..color = Colors.black38);
      _ball(c, o, b.n, 1, b);
    }

    // mo'ljal va kiy
    if ((s.showAim || s._striking) && !e.cue.potted) {
      final cue = e.cue;
      final cp = _p(cue.x, cue.y);
      if (s.placing && !s._striking) {
        c.drawCircle(
            cp,
            r + 8,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = _gold);
      } else {
        final dir = Offset(math.cos(s.aim), math.sin(s.aim));
        if (!s._striking) {
        final info = e.rayCast(s.aim);
        final end = cp + dir * info.dist;
        _dashed(
            c,
            cp + dir * r,
            end,
            Paint()
              ..color = Colors.white.withOpacity(.8)
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round);
        c.drawCircle(
            end,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = Colors.white.withOpacity(.75));
        final hit = info.hit;
        if (hit != null) {
          final hp = _p(hit.x, hit.y);
          final vx = hp.dx - end.dx, vy = hp.dy - end.dy;
          final nl = math.sqrt(vx * vx + vy * vy);
          if (nl > 0) {
            c.drawLine(
                hp,
                hp + Offset(vx / nl, vy / nl) * 110,
                Paint()
                  ..color = _gold
                  ..strokeWidth = 4
                  ..strokeCap = StrokeCap.round);
          }
        }
        }
        // kiy
        c.save();
        c.clipRect(field.inflate(_rail));
        final basePull = 14 + s.power * 70;
        double pull = basePull;
        if (s._striking) {
          // avval biroz orqaga tortiladi, so'ng oldinga otiladi
          final k = (s._strikeT / s._strikeDur).clamp(0.0, 1.0);
          if (k < .35) {
            pull = basePull * (1 + .25 * (k / .35));
          } else {
            final q = (k - .35) / .65;
            pull = basePull * 1.25 * (1 - q * q);
          }
        }
        final a = cp - dir * (r + pull);
        c.drawLine(
            a,
            a - dir * 520,
            Paint()
              ..color = const Color(0xFF3B2412)
              ..strokeWidth = 12
              ..strokeCap = StrokeCap.round);
        c.drawLine(
            a,
            a - dir * 340,
            Paint()
              ..color = const Color(0xFFE2C08A)
              ..strokeWidth = 9
              ..strokeCap = StrokeCap.round);
        c.drawLine(
            a,
            a - dir * 8,
            Paint()
              ..color = const Color(0xFF6EC1E4)
              ..strokeWidth = 9
              ..strokeCap = StrokeCap.round);
        c.restore();
      }
    }

    // pastki qator: stoldagi / tushgan sharlar
    for (int n = 1; n <= 9; n++) {
      final o = Offset(70.0 + (n - 1) * 58, 862);
      _ball(c, o, n, .8);
      final b = e.ball(n);
      if (b != null && b.potted) {
        c.drawCircle(o, r * .8 + 0.5, Paint()..color = const Color(0xCC0C0D10));
      }
    }
  }

  void _dashed(Canvas c, Offset a, Offset b, Paint p) {
    final d = b - a;
    final len = d.distance;
    if (len < 1) return;
    final u = d / len;
    double t = 0;
    while (t < len) {
      final t2 = math.min(t + 12, len);
      c.drawLine(a + u * t, a + u * t2, p);
      t += 22;
    }
  }

  void _ball(Canvas c, Offset p, int n, double sc, [BallState? st]) {
    final rad = BilliardEngine.r * sc;
    final col = _ballColors[n];
    const white = Color(0xFFF5F5F0);
    final sx = st?.sx ?? 0, sy = st?.sy ?? 0, sz = st?.sz ?? 1;
    final kx = st?.kx ?? 0, ky = st?.ky ?? 1;
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: p, radius: rad)));
    c.drawCircle(p, rad, Paint()..color = (n == 0 || n == 9) ? white : col);
    if (n == 9) {
      // yo'l-yo'l: o'qi (kx,ky,kz) bo'lgan belbog' — shar aylanganda u ham aylanadi
      final m = math.sqrt(kx * kx + ky * ky);
      if (m >= 0.6) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(math.atan2(ky, kx));
        final t = math.min(2 * 0.575 * rad / m, 2 * rad + 2);
        c.drawRect(Rect.fromCenter(center: Offset.zero, width: t, height: rad * 2 + 2), Paint()..color = col);
        c.restore();
      } else {
        c.drawCircle(p, rad, Paint()..color = col);
        final rw = rad * 0.818 * math.sqrt(1 - (m / 0.6) * (m / 0.6));
        c.drawCircle(p, rw, Paint()..color = white);
      }
    }
    if (n > 0) {
      // raqam dog'i sharning ikki qarama-qarshi tomonida; ko'rinib turganini chizamiz
      final f = sz >= 0 ? 1.0 : -1.0;
      final dx = sx * f, dy = sy * f, dz = sz * f;
      final ang = math.atan2(dy, dx);
      c.save();
      c.translate(p.dx + dx * rad, p.dy + dy * rad);
      c.rotate(ang);
      c.scale(math.max(dz, 0.05), 1);
      c.drawCircle(Offset.zero, rad * .52, Paint()..color = white);
      c.rotate(-ang);
      if (dz > 0.3) {
        final tp = s.nums[n];
        c.scale(sc, sc);
        tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      }
      c.restore();
    }
    final shade = RadialGradient(
      center: const Alignment(-.4, -.45),
      radius: 1.0,
      colors: [Colors.white.withOpacity(.55), Colors.white.withOpacity(0), Colors.black.withOpacity(.38)],
      stops: const [0.0, 0.5, 1.0],
    );
    c.drawCircle(p, rad, Paint()..shader = shade.createShader(Rect.fromCircle(center: p, radius: rad)));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _TablePainter old) => true;
}
