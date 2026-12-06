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

class _BilliardScreenState extends State<BilliardScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const double _step = 1 / 240;

  final eng = BilliardEngine();
  final _rnd = math.Random();
  final _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker;
  late final List<TextPainter> nums;
  Duration _last = Duration.zero;
  double _acc = 0;
  int _lastSnd = 0;
  int _lastCush = 0;

  bool started = false, vsAi = true, rolling = false, placing = false, over = false;
  bool _aiBusy = false;
  int turn = 0;
  int? winner;
  double aim = 0, power = .65;
  double spinV = 0, spinS = 0; // oq shar aylanishi: tepa/past, chap/o'ng (-1..1)
  double _strikeSV = 0, _strikeSS = 0;
  final List<_Drop> _drops = [];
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

  // ---- chiqish / aloqa nazorati ----
  bool _leaveSent = false, _oppLag = false, _oppPaused = false;
  Timer? _hbTimer;
  int _oppSeenAt = 0;
  Object? _oppHbVal;

  bool get humanTurn => net ? (started && turn == mySide) : (!vsAi || turn == 0);
  bool get showAim => started && !over && !rolling && (!net || turn == mySide);

  String _name(int i) {
    if (net) return i == mySide ? myName : oppName;
    return vsAi ? (i == 0 ? 'Siz' : 'Kompyuter') : (i == 0 ? '1-o‘yinchi' : '2-o‘yinchi');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
      if (now - _lastSnd < 45) return;
      _lastSnd = now;
      Sfx.billiardHit(strength);
    };
    eng.onCushion = (strength) {
      if (strength < 60) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastCush < 60) return;
      _lastCush = now;
      Sfx.billiardCushion(strength);
    };
    eng.onPot = () => Sfx.billiardPot();
    eng.onPotAt = (n, px, py, bx, by) => _drops.add(_Drop(n, bx, by, px, py));
    _resetAim();
    if (net) _initNet();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Ekran qanday yopilmasin (orqaga, boshqa ekran, ...) — raqibga albatta xabar beramiz
    if (net && started && !over) _announceLeave();
    _hbTimer?.cancel();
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
    _recorded = false;
    rewardText = '';
    _drops.clear();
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
    final sv = speed == null ? spinV : 0.0; // kompyuter spin ishlatmaydi
    final ss = speed == null ? spinS : 0.0;
    if (net) {
      _send({'t': 'bshot', 'a': aim, 's': sp, 'cx': eng.cue.x, 'cy': eng.cue.y, 'sv': sv, 'ss': ss});
    }
    _remote = false;
    _beginStrike(sp, sv, ss);
    spinV = 0;
    spinS = 0;
    setState(() {});
  }

  /// Kiy zarbasi animatsiyasini boshlaydi; tugagach (_onTick) shar uchadi.
  void _beginStrike(double sp, [double sv = 0, double ss = 0]) {
    _strikeSpeed = sp;
    _strikeSV = sv;
    _strikeSS = ss;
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
    for (final d in _drops) {
      d.t += dt;
    }
    _drops.removeWhere((d) => d.t >= _Drop.life);
    if (_striking) {
      _strikeT += dt;
      if (_strikeT < _strikeDur) {
        _repaint.value++;
        return;
      }
      _striking = false;
      Sfx.billiardCue(_strikeSpeed);
      eng.shoot(aim, _strikeSpeed, spinV: _strikeSV, spinS: _strikeSS);
    }
    _acc += dt;
    while (_acc >= _step) {
      eng.step(_step);
      _acc -= _step;
    }
    _repaint.value++;
    if (!eng.anyMoving && _drops.isEmpty) {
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
      if (!net && vsAi) _record(who == 0);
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
      c.startKeepAlive(timeoutSec: 45);
      if (mySide == 0) {
        eng.reset();
        _startNet();
        _send({'t': 'binit', 'b': _balls()});
      }
    } else {
      _roomSub = RoomService.watch(widget.room!).listen(_onRoom);
      _hbTimer = Timer.periodic(const Duration(seconds: 6), (_) => _hbTick());
    }
  }

  /// Online: o'zimning "tirikman" belgim + raqibning belgisi to'xtab qolmaganini tekshirish
  void _hbTick() {
    if (!mounted || over || !_sideKnown) return;
    RoomService.heartbeat(widget.room!, mySide);
    // Raqib heartbeat yuborgan bo'lsagina (yangi versiya) kuzatamiz
    if (_oppHbVal == null) return;
    final quiet = DateTime.now().millisecondsSinceEpoch - _oppSeenAt;
    final lag = quiet > 14000;
    if (lag != _oppLag) setState(() => _oppLag = lag);
    if (quiet > 35000) {
      RoomService.finish(widget.room!, mySide == 0 ? 'white' : 'black', 'abandon');
      _opponentGone('Raqib o‘yindan chiqib ketdi (aloqa yo‘q)');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!net || !started || over) return;
    if (state == AppLifecycleState.resumed) {
      _oppSeenAt = DateTime.now().millisecondsSinceEpoch; // o'zimiz fonda bo'lganda raqibni noto'g'ri "ketdi" demaslik uchun
      if (isOnline) RoomService.heartbeat(widget.room!, mySide);
      if (isLan) widget.lan!.send({'t': 'bback', 'p': mySide});
    } else if (state == AppLifecycleState.paused) {
      if (isLan) widget.lan!.send({'t': 'bpause', 'p': mySide});
    }
  }

  /// Raqibga "men chiqdim" deb bildiradi (bir marta)
  void _announceLeave() {
    if (_leaveSent || !net) return;
    _leaveSent = true;
    try {
      if (isLan) {
        widget.lan?.send({'t': 'bleave', 'p': mySide});
      } else if (isOnline) {
        if (!_sideKnown) {
          RoomService.cancel(widget.room!);
        } else {
          _send({'t': 'bleave'});
          RoomService.finish(widget.room!, mySide == 0 ? 'black' : 'white', started ? 'leave' : 'cancel');
        }
      }
    } catch (_) {}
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
    _oppSeenAt = DateTime.now().millisecondsSinceEpoch;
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
      case 'bleave':
        _opponentGone('Raqib o‘yindan chiqib ketdi');
        break;
      case 'bpause':
        setState(() {
          _oppLag = true;
          _oppPaused = true;
        });
        break;
      case 'bback':
        setState(() {
          _oppLag = false;
          _oppPaused = false;
        });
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
    _beginStrike(sp, (m['sv'] as num?)?.toDouble() ?? 0, (m['ss'] as num?)?.toDouble() ?? 0);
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
    _drops.clear();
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
      _oppSeenAt = DateTime.now().millisecondsSinceEpoch;
      RoomService.heartbeat(widget.room!, mySide);
      if (mySide == 0) {
        eng.reset();
        _startNet();
        _send({'t': 'binit', 'b': _balls()});
      }
      setState(() {});
    }
    final hb = d[mySide == 0 ? 'hb1' : 'hb0'];
    if (hb != null && hb.toString() != _oppHbVal?.toString()) {
      _oppHbVal = hb;
      _oppSeenAt = DateTime.now().millisecondsSinceEpoch;
      if (_oppLag && !_oppPaused) setState(() => _oppLag = false);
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
    if (d['status'] == 'finished' && !over) {
      final r = d['reason'];
      final w = d['winner'];
      final winSide = w == 'white' ? 0 : (w == 'black' ? 1 : null);
      if (winSide == mySide && (r == 'resign' || r == 'leave' || r == 'abandon' || r == 'cancel')) {
        _opponentGone(r == 'resign' ? 'Raqib taslim bo‘ldi' : 'Raqib o‘yindan chiqib ketdi');
      }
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
    if (over) return;
    if (!started) {
      // o'yin boshlanmasdan raqib chiqib ketdi
      if (mounted) toast(context, 'Raqib chiqib ketdi');
      _leaveSent = true;
      _exit();
      return;
    }
    over = true;
    _drops.clear();
    _oppLag = false;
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
    final ai = !net && vsAi;
    if (_recorded || !(isOnline || ai)) return;
    _recorded = true;
    final uid = AuthService.user?.uid;
    if (uid == null) return;
    try {
      final rw = await UserService.record(
        uid: uid,
        game: 'billiard',
        result: win ? 'win' : 'loss',
        mode: ai ? 'ai' : 'online',
        oppRating: oppRating,
        oppName: ai ? 'Kompyuter' : oppName,
        level: 1,
      ).timeout(const Duration(seconds: 6));
      final parts = <String>[];
      if (rw.coins > 0) parts.add('+${rw.coins} tanga');
      if (rw.stars > 0) parts.add('+${rw.stars} ⭐');
      if (rw.delta != 0) parts.add('reyting ${rw.delta > 0 ? '+' : ''}${rw.delta}');
      if (rw.rankUp != null) parts.add('Yangi daraja: ${rw.rankUp!.name}${rw.rankBonus > 0 ? ' (+${rw.rankBonus} tanga)' : ''}');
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
      if (isLan) widget.lan?.send({'t': 'bresign', 'p': mySide});
      _leaveSent = true;
      if (isOnline) {
        RoomService.finish(widget.room!, mySide == 0 ? 'black' : 'white', 'resign');
        _record(false);
      }
    } else if (net && !over) {
      _announceLeave(); // o'yin hali boshlanmagan: xonani yopamiz / raqibga bildiramiz
    }
    _exit();
  }

  /// Faqat shu ekranni yopadi (ilovadan chiqib ketmasligi uchun tekshiruv bilan)
  void _exit() {
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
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
        if (net && _oppLag && started && !over)
          Positioned(
            left: 120,
            top: 112,
            width: 1140,
            height: 46,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xDDB3261E), borderRadius: BorderRadius.circular(23)),
                child: Text(_oppPaused ? 'Raqib ilovadan vaqtincha chiqdi...' : 'Raqib bilan aloqa sust, kutilmoqda...',
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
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
        left: 1486,
        top: 112,
        width: 110,
        child: Column(children: [
          const Text('Kuch', style: TextStyle(color: Colors.white70, fontSize: 26, fontWeight: FontWeight.w700)),
          Text('${(power * 100).round()}%',
              style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
        ]),
      ),
      const Positioned(
        left: 1340,
        top: 150,
        width: 150,
        child: Text('Aylantirish',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 26, fontWeight: FontWeight.w700)),
      ),
      _spinPad(enabled && !placing),
      Positioned(
        left: 1340,
        top: 356,
        width: 150,
        height: 50,
        child: GestureDetector(
          onTap: enabled && !placing
              ? () => setState(() {
                    spinV = 0;
                    spinS = 0;
                  })
              : null,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(25)),
            child: const Text('Markazga', style: TextStyle(color: Colors.white70, fontSize: 24, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
      Positioned(
        left: 1500,
        top: barTop,
        width: 76,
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
        left: 1350,
        top: 690,
        width: 230,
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

  Widget _spinPad(bool enabled) {
    const sz = 150.0;
    return Positioned(
      left: 1340,
      top: 196,
      width: sz,
      height: sz,
      child: Opacity(
        opacity: enabled ? 1 : .4,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => _setSpin(d.localPosition, sz),
          onPanUpdate: (d) => _setSpin(d.localPosition, sz),
          child: CustomPaint(painter: _SpinPainter(spinS, spinV), size: const Size(sz, sz)),
        ),
      ),
    );
  }

  void _setSpin(Offset lp, double sz) {
    if (!started || over || rolling || !humanTurn || placing) return;
    final k = sz / 2 * .74;
    var dx = (lp.dx - sz / 2) / k, dy = (lp.dy - sz / 2) / k;
    final m = math.sqrt(dx * dx + dy * dy);
    if (m > 1) {
      dx /= m;
      dy /= m;
    }
    if (m < .08) {
      dx = 0;
      dy = 0;
    }
    setState(() {
      spinS = dx;
      spinV = -dy;
    });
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
      _bigBtn('Chiqish', Icons.logout_rounded, _exit, dark: true),
    ]);
  }
}


// -------------------------------------------------------------------- chizish

/// Cho'ntakka tushayotgan shar animatsiyasi
class _Drop {
  static const double life = .32;
  final int n;
  final double x, y, px, py;
  double t = 0;
  _Drop(this.n, this.x, this.y, this.px, this.py);
}

/// Oq sharning aylanish tanlagichi (tepa = follow, past = draw, yon = english)
class _SpinPainter extends CustomPainter {
  final double ss, sv;
  _SpinPainter(this.ss, this.sv);

  @override
  void paint(Canvas c, Size size) {
    final o = size.center(Offset.zero);
    final r = size.width / 2;
    c.drawCircle(o + const Offset(0, 4), r, Paint()..color = Colors.black45);
    c.drawCircle(
        o,
        r,
        Paint()
          ..shader = ui.Gradient.radial(o + Offset(-r * .3, -r * .35), r * 1.4,
              const [Color(0xFFFFFFFF), Color(0xFFE8E8E2), Color(0xFFB9B9B0)], const [0, .55, 1]));
    c.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = _gold);
    final grid = Paint()
      ..color = Colors.black26
      ..strokeWidth = 2;
    c.drawLine(o + Offset(-r * .85, 0), o + Offset(r * .85, 0), grid);
    c.drawLine(o + Offset(0, -r * .85), o + Offset(0, r * .85), grid);
    c.drawCircle(
        o,
        r * .74,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.black26);
    final d = o + Offset(ss * r * .74, -sv * r * .74);
    c.drawCircle(d + const Offset(1, 2), 13, Paint()..color = Colors.black38);
    c.drawCircle(d, 13, Paint()..color = const Color(0xFFD7263D));
    c.drawCircle(d + const Offset(-4, -4), 4, Paint()..color = Colors.white70);
  }

  @override
  bool shouldRepaint(covariant _SpinPainter old) => old.ss != ss || old.sv != sv;
}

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

  Path _diamond(Offset o, double k) => Path()
    ..moveTo(o.dx, o.dy - k)
    ..lineTo(o.dx + k * .8, o.dy)
    ..lineTo(o.dx, o.dy + k)
    ..lineTo(o.dx - k * .8, o.dy)
    ..close();

  /// Statik qism: fon, yog'och bort, rezina yostiqlar, movut, cho'ntaklar, olmoslar
  void _drawTable(Canvas c) {
    const w = BilliardEngine.w, h = BilliardEngine.h;
    final field = Rect.fromLTWH(_fx, _fy, w, h);

    // fon (xona yorug'ligi)
    c.drawRect(
        const Rect.fromLTWH(0, 0, _cw, _ch),
        Paint()
          ..shader = ui.Gradient.radial(
              const Offset(_cw / 2, _ch / 2 + 40), 1050, const [Color(0xFF20252F), Color(0xFF0B0C10)], const [0, 1]));

    // yog'och bort
    final outer = RRect.fromRectAndRadius(field.inflate(_rail), const Radius.circular(44));
    c.drawRRect(
        outer.shift(const Offset(0, 18)),
        Paint()
          ..color = Colors.black.withOpacity(.6)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24));
    c.drawRRect(
        outer,
        Paint()
          ..shader = ui.Gradient.linear(outer.outerRect.topCenter, outer.outerRect.bottomCenter,
              const [Color(0xFF86532D), Color(0xFF5B341A), Color(0xFF3A2113)], const [0, .5, 1]));
    // yog'och tolalari
    c.save();
    c.clipRRect(outer);
    final gr = math.Random(5);
    for (int i = 0; i < 110; i++) {
      final y = outer.top + gr.nextDouble() * outer.height;
      final wob = gr.nextDouble() * 9;
      final pn = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8 + gr.nextDouble() * 1.8
        ..color = (gr.nextBool() ? Colors.black : const Color(0xFFC08A56)).withOpacity(.05 + gr.nextDouble() * .08);
      final path = Path()
        ..moveTo(outer.left, y)
        ..cubicTo(outer.left + outer.width * .3, y + wob, outer.left + outer.width * .6, y - wob, outer.right,
            y + wob * .5);
      c.drawPath(path, pn);
    }
    c.restore();
    // qirra yaltirashi
    c.drawRRect(
        outer.deflate(2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white.withOpacity(.16));

    // yostiq ostidagi chuqurcha
    final lip = RRect.fromRectAndRadius(field.inflate(30), const Radius.circular(16));
    c.drawRRect(lip.inflate(4), Paint()..color = const Color(0xFF1B0F08));
    c.drawRRect(lip, Paint()..color = const Color(0xFF08452C));

    // rezina yostiqlar (bort) — movutdan to'qroq
    final cush = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(lip)
      ..addRect(field);
    c.drawPath(
        cush,
        Paint()
          ..shader = ui.Gradient.radial(field.center, 780, const [Color(0xFF148F5B), Color(0xFF0A6844)], const [0, 1]));
    // yostiqning yoritilgan qirrasi
    c.drawRect(
        field.inflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF52D49C).withOpacity(.55));
    c.drawRRect(
        lip.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.black.withOpacity(.4));

    // movut
    c.drawRect(
        field,
        Paint()
          ..shader = ui.Gradient.radial(Offset(field.center.dx - 80, field.center.dy - 50), 780,
              const [Color(0xFF1FA06A), Color(0xFF0F7C4F), Color(0xFF085A3B)], const [0, .6, 1]));
    // movut to'qimasi
    final nz = math.Random(11);
    final dot = Paint();
    for (int i = 0; i < 4200; i++) {
      dot.color = (i.isEven ? Colors.white : Colors.black).withOpacity(0.025 + nz.nextDouble() * 0.04);
      c.drawRect(Rect.fromLTWH(_fx + nz.nextDouble() * w, _fy + nz.nextDouble() * h, 1.6, 1.6), dot);
    }
    // bort ostidagi ichki soya
    c.save();
    c.clipRect(field);
    c.drawRect(
        field,
        Paint()
          ..color = Colors.black.withOpacity(.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 30
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13));
    c.restore();

    // chiziqlar, nuqtalar, yozuv
    final line = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2;
    c.drawLine(_p(BilliardEngine.headX, 0), _p(BilliardEngine.headX, h), line);
    c.drawCircle(_p(BilliardEngine.footX, BilliardEngine.midY), 4.5, Paint()..color = Colors.white38);
    c.drawCircle(_p(BilliardEngine.headX, BilliardEngine.midY), 4.5, Paint()..color = Colors.white30);
    final tp = TextPainter(
      text: TextSpan(
          text: 'NEXT BOARD',
          style: TextStyle(
              color: Colors.white.withOpacity(.07), fontSize: 54, fontWeight: FontWeight.w900, letterSpacing: 9)),
      textDirection: TextDirection.ltr,
    )..layout();
    c.save();
    c.translate(_fx + w * .125, _fy + h / 2);
    c.rotate(-math.pi / 2);
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    c.restore();

    // cho'ntaklar: metall halqa, teri, chuqur teshik
    for (final p in BilliardEngine.pockets) {
      final o = _p(p.x, p.y);
      c.drawCircle(
          o,
          p.r * 1.6,
          Paint()
            ..shader = ui.Gradient.radial(
                o, p.r * 1.6, [Colors.black.withOpacity(.5), Colors.black.withOpacity(0)], const [.5, 1]));
      c.drawCircle(
          o,
          p.r * 1.16,
          Paint()
            ..shader = ui.Gradient.linear(o + Offset(-p.r, -p.r), o + Offset(p.r, p.r),
                const [Color(0xFFEBD9AA), Color(0xFF8A6A32), Color(0xFFD2B67E)], const [0, .55, 1]));
      c.drawCircle(o, p.r * 1.03, Paint()..color = const Color(0xFF2A190E));
      c.drawCircle(
          o,
          p.r * .95,
          Paint()
            ..shader = ui.Gradient.radial(o + Offset(0, p.r * .1), p.r * .95,
                const [Color(0xFF000000), Color(0xFF070707), Color(0xFF222222)], const [0, .72, 1]));
    }

    // bort ustidagi sadaf "olmoslar"
    final dp = Paint()..color = const Color(0xFFEFE2BD);
    final dk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.black45;
    void dia(Offset o) {
      final pth = _diamond(o, 7);
      c.drawPath(pth, dp);
      c.drawPath(pth, dk);
    }

    for (int i = 1; i < 8; i++) {
      if (i == 4) continue;
      final x = _fx + w * i / 8;
      dia(Offset(x, _fy - 40));
      dia(Offset(x, _fy + h + 40));
    }
    for (int i = 1; i < 4; i++) {
      final y = _fy + h * i / 4;
      dia(Offset(_fx - 40, y));
      dia(Offset(_fx + w + 40, y));
    }
  }

  void _shadow(Canvas c, Offset o, double r) {
    final so = o + Offset(r * .24, r * .36);
    c.drawCircle(
        so,
        r * 1.4,
        Paint()
          ..shader = ui.Gradient.radial(
              so, r * 1.4, [Colors.black.withOpacity(.55), Colors.black.withOpacity(0)], const [.42, 1]));
  }

  /// Dinamik qism: sharlar, mo'ljal, kiy, pastdagi sharlar qatori
  void _drawDynamic(Canvas c, Rect field, double w, double h, double r) {
    for (final b in e.balls) {
      if (b.potted) continue;
      _shadow(c, _p(b.x, b.y), r);
    }

    // cho'ntakka tushayotgan sharlar
    for (final d in s._drops) {
      final k = (d.t / _Drop.life).clamp(0.0, 1.0);
      final o = Offset.lerp(_p(d.x, d.y), _p(d.px, d.py), k * k)!;
      final sc = 1 - .5 * k;
      _ball(c, o, d.n, sc);
      c.drawCircle(o, r * sc, Paint()..color = Colors.black.withOpacity(.8 * k));
    }

    for (final b in e.balls) {
      if (b.potted) continue;
      _ball(c, _p(b.x, b.y), b.n, 1, b);
    }

    // mo'ljal va kiy
    if ((s.showAim || s._striking) && !e.cue.potted) {
      final cue = e.cue;
      final cp = _p(cue.x, cue.y);
      if (s.placing && !s._striking) {
        c.drawCircle(
            cp,
            r + 9,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.5
              ..color = _gold);
        c.drawCircle(cp, r + 9, Paint()..color = _gold.withOpacity(.12));
      } else {
        final dir = Offset(math.cos(s.aim), math.sin(s.aim));
        if (!s._striking) _drawGuide(c, field, cp, dir, r);

        // kiy zarbasi: avval biroz orqaga tortiladi, so'ng oldinga otiladi
        final basePull = 14 + s.power * 70;
        double pull = basePull;
        if (s._striking) {
          final k = (s._strikeT / s._strikeDur).clamp(0.0, 1.0);
          if (k < .35) {
            pull = basePull * (1 + .25 * (k / .35));
          } else {
            final q = (k - .35) / .65;
            pull = basePull * 1.25 * (1 - q * q);
          }
        }
        final perp = Offset(-dir.dy, dir.dx);
        final sideOff = (s._striking ? s._strikeSS : s.spinS) * r * .55;
        final tip = cp - dir * (r + pull) + perp * sideOff;
        c.save();
        c.clipRect(field.inflate(_rail));
        _drawCue(c, tip, dir);
        c.restore();
      }
    }

    // pastki qator: stoldagi / tushgan sharlar
    c.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(34, 834, 520, 56), const Radius.circular(28)),
        Paint()..color = Colors.white.withOpacity(.06));
    for (int n = 1; n <= 9; n++) {
      final o = Offset(70.0 + (n - 1) * 58, 862);
      _ball(c, o, n, .8);
      final b = e.ball(n);
      if (b != null && b.potted) {
        c.drawCircle(o, r * .8 + 0.5, Paint()..color = const Color(0xDD0C0D10));
      }
    }
  }

  /// Mo'ljal yo'li: oq shar yo'li, "arvoh shar", nishon shar va oq sharning og'ishi, bortdan qaytish
  void _drawGuide(Canvas c, Rect field, Offset cp, Offset dir, double r) {
    final info = e.rayCast(s.aim);
    final end = cp + dir * info.dist;
    _dashed(
        c,
        cp + dir * r,
        end,
        Paint()
          ..color = Colors.white.withOpacity(.85)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round);
    c.drawCircle(end, r, Paint()..color = Colors.white.withOpacity(.10));
    c.drawCircle(
        end,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white.withOpacity(.8));
    final hit = info.hit;
    if (hit != null) {
      final hp = _p(hit.x, hit.y);
      final v = hp - end;
      final nl = v.distance;
      if (nl > 0) {
        final n = v / nl;
        // nishon shar yo'li
        c.drawLine(
            hp + n * r,
            hp + n * (r + 120),
            Paint()
              ..color = _gold
              ..strokeWidth = 4
              ..strokeCap = StrokeCap.round);
        // oq sharning urilgandan keyingi og'ishi (urinma bo'ylab)
        final dn = dir.dx * n.dx + dir.dy * n.dy;
        final tv = Offset(dir.dx - dn * n.dx, dir.dy - dn * n.dy);
        final tl = tv.distance;
        if (tl > .05) {
          _dashed(
              c,
              end + tv / tl * r,
              end + tv / tl * (r + 40 + 90 * tl),
              Paint()
                ..color = Colors.white.withOpacity(.55)
                ..strokeWidth = 2.5
                ..strokeCap = StrokeCap.round);
        }
      }
    } else {
      // bortga urilib qaytish
      final hx = (end.dx - field.left) <= r + 1.5 || (field.right - end.dx) <= r + 1.5;
      final hy = (end.dy - field.top) <= r + 1.5 || (field.bottom - end.dy) <= r + 1.5;
      if (hx || hy) {
        final nd = Offset(hx ? -dir.dx : dir.dx, hy ? -dir.dy : dir.dy);
        c.save();
        c.clipRect(field);
        _dashed(
            c,
            end,
            end + nd * 170,
            Paint()
              ..color = Colors.white.withOpacity(.35)
              ..strokeWidth = 2.5
              ..strokeCap = StrokeCap.round);
        c.restore();
      }
    }
  }

  /// Kiy: tipi, ferula, yog'och tanasi, qo'lbop va halqalar, soyasi bilan
  void _drawCue(Canvas c, Offset tip, Offset dir) {
    const len = 640.0;
    final perp = Offset(-dir.dy, dir.dx);
    Path seg(double d0, double d1, double w0, double w1) {
      final a = tip - dir * d0, b = tip - dir * d1;
      return Path()
        ..moveTo(a.dx + perp.dx * w0 / 2, a.dy + perp.dy * w0 / 2)
        ..lineTo(b.dx + perp.dx * w1 / 2, b.dy + perp.dy * w1 / 2)
        ..lineTo(b.dx - perp.dx * w1 / 2, b.dy - perp.dy * w1 / 2)
        ..lineTo(a.dx - perp.dx * w0 / 2, a.dy - perp.dy * w0 / 2)
        ..close();
    }

    final tail = tip - dir * len;
    // soya
    c.drawPath(
        seg(0, len, 8, 19).shift(const Offset(6, 9)),
        Paint()
          ..color = Colors.black.withOpacity(.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    // shaft (zarb beruvchi qism)
    c.drawPath(
        seg(20, len * .62, 8, 13.5),
        Paint()
          ..shader = ui.Gradient.linear(
              tip, tail, const [Color(0xFFF6E2B8), Color(0xFFE2BE82), Color(0xFFCFA466)], const [0, .5, 1]));
    // butt (qo'lbop)
    c.drawPath(
        seg(len * .62, len, 13.5, 19),
        Paint()
          ..shader = ui.Gradient.linear(
              tip - dir * len * .62, tail, const [Color(0xFF3B2314), Color(0xFF1B0F08)], const [0, 1]));
    // oltin halqalar
    final ring = Paint()..color = const Color(0xFFE2B454);
    c.drawPath(seg(len * .615, len * .635, 13.7, 14.2), ring);
    c.drawPath(seg(len * .86, len * .875, 17.2, 17.6), ring);
    // ferula va charm tip
    c.drawPath(seg(5, 22, 8, 8), Paint()..color = const Color(0xFFF4F1E8));
    c.drawPath(seg(0, 5.5, 7.6, 8), Paint()..color = const Color(0xFF4FA8D6));
    // yorug' chiziq
    c.drawLine(
        tip - dir * 30 - perp * 2,
        tip - dir * (len * .6) - perp * 3.2,
        Paint()
          ..color = Colors.white.withOpacity(.35)
          ..strokeWidth = 1.6);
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
    // hajm: yorug'lik, qirradagi qorong'ilik
    c.drawCircle(
        p,
        rad,
        Paint()
          ..shader = ui.Gradient.radial(
              p + Offset(-rad * .3, -rad * .36),
              rad * 1.3,
              [
                Colors.white.withOpacity(.30),
                Colors.white.withOpacity(0),
                Colors.black.withOpacity(.22),
                Colors.black.withOpacity(.58)
              ],
              const [0, .45, .78, 1]));
    // movutdan qaytgan yashil aks (pastda)
    c.drawCircle(
        p,
        rad,
        Paint()
          ..shader = ui.Gradient.radial(p + Offset(rad * .45, rad * .72), rad * .95,
              const [Color(0x551FB878), Color(0x001FB878)], const [0, 1]));
    // yaltiroq nur dog'i
    final hl = p + Offset(-rad * .38, -rad * .44);
    c.drawCircle(
        hl,
        rad * .36,
        Paint()
          ..shader = ui.Gradient.radial(
              hl, rad * .36, [Colors.white.withOpacity(.95), Colors.white.withOpacity(0)], const [0, 1]));
    c.drawCircle(hl + Offset(-rad * .04, -rad * .04), rad * .08, Paint()..color = Colors.white.withOpacity(.95));
    c.restore();
    // nozik qirra
    c.drawCircle(
        p,
        rad - .4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = Colors.black.withOpacity(.25));
  }

  @override
  bool shouldRepaint(covariant _TablePainter old) => true;
}
