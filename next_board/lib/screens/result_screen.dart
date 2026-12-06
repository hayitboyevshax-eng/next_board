import 'dart:math' as math;
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../services/rank_service.dart';
import '../widgets/rank_widgets.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_screen.dart';
import 'lan_screen.dart';
import 'online_screen.dart';

class ResultScreen extends StatefulWidget {
  final String kind; // win | loss | draw
  final String title, sub, game, mode;
  final Reward? reward;
  final int level;
  final String? room;
  final int timeMs;
  final bool winnerTop; // faqat 'local' rejim: g'olib tepada o'tirgan o'yinchi bo'lsa, yozuv unga qarab aylantiriladi
  const ResultScreen({
    required this.kind,
    required this.title,
    required this.sub,
    required this.reward,
    required this.game,
    required this.mode,
    this.level = 1,
    this.room,
    this.timeMs = 300000,
    this.winnerTop = false,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with SingleTickerProviderStateMixin {
  // --- tanga/yulduz "uchib o'tish" animatsiyasi ---
  static const _totalMs = 2700;
  static const _flightMs = 700;
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _totalMs));
  final _coinSrc = GlobalKey();
  final _starSrc = GlobalKey();
  final _coinDst = GlobalKey();
  final _starDst = GlobalKey();
  OverlayEntry? _overlay;

  bool _ready = false; // jami tanga o'qildi
  int _coinFrom = 0, _coinTo = 0; // yuqoridagi hisoblagich boshi/oxiri
  int _starFrom = 0, _starTo = 0;
  int _coinN = 0, _starN = 0; // uchadigan zarrachalar soni
  Offset? _coinA, _coinB, _starA, _starB; // global koordinatalar

  Reward? get r => widget.reward;
  bool get _hasCoins => (r?.coins ?? 0) > 0;
  bool get _hasStars => (r?.stars ?? 0) > 0;

  // i-zarracha boshlanish vaqti (ms)
  int _coinStart(int i) => 600 + i * 110;
  int _starStart(int i) => 850 + i * 130;

  @override
  void initState() {
    super.initState();
    if (r != null && (_hasCoins || _hasStars)) _load();
  }

  Future<void> _load() async {
    final reward = r!;
    final uid = AuthService.user?.uid;
    if (uid == null) return;
    try {
      final snap = await UserService.ref(uid).get();
      final total = ((snap.data()?['coins'] ?? 0) as num).toInt();
      if (!mounted) return;
      final gain = reward.coins + (reward.rankUp != null ? reward.rankBonus : 0);
      _coinTo = total;
      _coinFrom = (total - gain).clamp(0, total);
      _starTo = reward.newStars;
      _starFrom = (reward.newStars - reward.stars).clamp(0, reward.newStars);
      _coinN = _hasCoins ? reward.coins.clamp(1, 6) : 0;
      _starN = _hasStars ? reward.stars.clamp(1, 5) : 0;
      setState(() => _ready = true);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future.delayed(const Duration(milliseconds: 450));
        if (!mounted) return;
        _start();
      });
    } catch (_) {
      // jami ma'lum bo'lmasa — animatsiyasiz, oddiy ko'rinish
    }
  }

  Offset? _center(GlobalKey k) {
    final box = k.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  void _start() {
    _coinA = _center(_coinSrc);
    _coinB = _center(_coinDst);
    _starA = _center(_starSrc);
    _starB = _center(_starDst);
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) {
      _ctrl.value = 1;
      return;
    }
    _overlay = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Stack(children: [
            ..._particles(Icons.monetization_on_rounded, _coinA, _coinB, _coinN, _coinStart, 30, 20),
            ..._particles(Icons.star_rounded, _starA, _starB, _starN, _starStart, 32, 22),
          ]),
        ),
      ),
    );
    overlay.insert(_overlay!);
    _ctrl.forward().whenComplete(() {
      _overlay?.remove();
      _overlay = null;
    });
  }

  List<Widget> _particles(IconData icon, Offset? a, Offset? b, int n, int Function(int) startOf,
      double s0, double s1) {
    if (a == null || b == null || n == 0) return const [];
    final t = _ctrl.value * _totalMs;
    final out = <Widget>[];
    for (var i = 0; i < n; i++) {
      final p = ((t - startOf(i)) / _flightMs).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final e = Curves.easeInOutCubic.transform(p);
      final bulge = math.sin(math.pi * e) * -46; // yoy shaklida egilib uchadi
      final x = a.dx + (b.dx - a.dx) * e + bulge;
      final y = a.dy + (b.dy - a.dy) * e;
      final s = s0 + (s1 - s0) * e;
      final op = p > .88 ? (1 - p) / .12 : 1.0;
      out.add(Positioned(
        left: x - s / 2,
        top: y - s / 2,
        child: Opacity(opacity: op.clamp(0.0, 1.0), child: Icon(icon, color: C.gold, size: s)),
      ));
    }
    return out;
  }

  /// Nechta zarracha yetib bordi (t — ms)
  int _arrived(int n, int Function(int) startOf, double t) {
    var c = 0;
    for (var i = 0; i < n; i++) {
      if (t >= startOf(i) + _flightMs) c++;
    }
    return c;
  }

  /// [from] dan [to] gacha, n ta bo'lakning k tasi qo'shilgan qiymat
  int _shown(int from, int to, int n, int k) {
    if (n == 0 || k >= n) return k >= n && n > 0 ? to : from;
    return from + ((to - from) * k / n).round();
  }

  /// oxirgi yetib borishdan keyingi qisqa "puls"
  double _pulse(int n, int Function(int) startOf, double t) {
    var best = 0.0;
    for (var i = 0; i < n; i++) {
      final tt = (t - (startOf(i) + _flightMs)) / 260;
      if (tt > 0 && tt < 1) best = math.max(best, math.sin(math.pi * tt));
    }
    return 1 + .22 * best;
  }

  /// Manba (+10 / +1) — uchib ketgan sari xira tortadi
  double _srcOpacity(int n, int Function(int) startOf, double t) {
    if (n == 0) return 1;
    var launched = 0;
    for (var i = 0; i < n; i++) {
      if (t >= startOf(i)) launched++;
    }
    return 1 - .7 * launched / n;
  }

  Widget _pill(Key iconKey, IconData icon, int value, double scale) {
    return Transform.scale(
      scale: scale,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.gold.withOpacity(.45)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, key: iconKey, color: C.gold, size: 20),
          const SizedBox(width: 5),
          Text('$value', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }

  Widget _topTotals() {
    return SizedBox(
      height: 44,
      child: Align(
        alignment: Alignment.centerRight,
        child: AnimatedOpacity(
          opacity: _ready ? 1 : 0,
          duration: const Duration(milliseconds: 250),
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, __) {
              final t = _ctrl.value * _totalMs;
              final c = _shown(_coinFrom, _coinTo, _coinN, _arrived(_coinN, _coinStart, t));
              final s = _shown(_starFrom, _starTo, _starN, _arrived(_starN, _starStart, t));
              return Row(mainAxisSize: MainAxisSize.min, children: [
                if (_hasCoins)
                  _pill(_coinDst, Icons.monetization_on_rounded, c, _pulse(_coinN, _coinStart, t)),
                if (_hasCoins && _hasStars) const SizedBox(width: 8),
                if (_hasStars)
                  _pill(_starDst, Icons.star_rounded, s, _pulse(_starN, _starStart, t)),
              ]);
            },
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _overlay?.remove();
    _overlay = null;
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final win = widget.kind == 'win';
    final col = win ? C.gold : (widget.kind == 'draw' ? C.soft : C.red);
    final r = widget.reward;
    final showGain = r != null && (r.coins > 0 || r.stars > 0);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -.5),
            radius: 1.0,
            colors: [col.withOpacity(.18), C.bg],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(children: [
              if (showGain) _topTotals(),
              const Spacer(),
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: col.withOpacity(.35), blurRadius: 60, spreadRadius: 8)],
                ),
                child: Icon(
                  win ? Icons.emoji_events_rounded
                      : (widget.kind == 'draw' ? Icons.handshake_rounded : Icons.sentiment_dissatisfied_rounded),
                  size: 150, color: col),
              ),
              const SizedBox(height: 14),
              RotatedBox(
                quarterTurns: widget.winnerTop ? 2 : 0,
                child: Text(widget.title, textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 38, fontWeight: FontWeight.w800, color: col)),
              ),
              const SizedBox(height: 4),
              Text(widget.sub, style: TextStyle(color: C.muted)),
              const SizedBox(height: 22),
              if (showGain)
                AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, __) {
                    final t = _ctrl.value * _totalMs;
                    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Opacity(
                        opacity: _srcOpacity(_coinN, _coinStart, t),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.monetization_on_rounded, key: _coinSrc, color: C.gold, size: 30),
                          const SizedBox(width: 6),
                          Text('+${r!.coins}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                      const SizedBox(width: 28),
                      Opacity(
                        opacity: _srcOpacity(_starN, _starStart, t),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.star_rounded, key: _starSrc, color: C.gold, size: 32),
                          const SizedBox(width: 6),
                          Text('+${r!.stars}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ]);
                  },
                ),
              if (r != null && r.stars > 0) ...[
                const SizedBox(height: 14),
                Row(children: [
                  RankChip(RankService.of(r.newStars)),
                  const SizedBox(width: 12),
                  Expanded(child: RankProgress(r.newStars, prevStars: r.newStars - r.stars)),
                ]),
              ],
              if (r?.rankUp != null) _RankUpTrigger(r!.rankUp!, r.rankBonus),
              const SizedBox(height: 18),
              if (r != null && widget.mode == 'online')
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    const Crown(size: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Reyting ${r.delta >= 0 ? '+' : ''}${r.delta}',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        Text('Siz hozir: ${r.newRating}', style: TextStyle(color: C.muted)),
                      ]),
                    ),
                    Icon(r.delta >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                        color: r.delta >= 0 ? C.green : C.red),
                  ]),
                ),
              const Spacer(),
              WhiteButton('Yana o\u2018ynash', () {
                if (widget.mode == 'online') {
                  Navigator.popUntil(context, (r) => r.isFirst);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => OnlineScreen(game: widget.game)));
                } else if (widget.mode == 'lan') {
                  Navigator.popUntil(context, (r) => r.isFirst);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => LanScreen(game: widget.game)));
                } else {
                  Navigator.pushReplacement(context, MaterialPageRoute(
                      builder: (_) => GameScreen(
                          game: widget.game,
                          mode: widget.mode,
                          level: widget.level,
                          timeMs: widget.timeMs)));
                }
              }),
              const SizedBox(height: 10),
              DarkButton('Bosh sahifa', () => Navigator.popUntil(context, (r) => r.isFirst)),
              const SizedBox(height: 16),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Ekran ochilgach "Yangi daraja!" oynasini bir marta ko'rsatadi (o'zi ko'rinmaydi).
class _RankUpTrigger extends StatefulWidget {
  final Rank rank;
  final int bonus;
  const _RankUpTrigger(this.rank, this.bonus);
  @override
  State<_RankUpTrigger> createState() => _RankUpTriggerState();
}

class _RankUpTriggerState extends State<_RankUpTrigger> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) showRankUp(context, widget.rank, widget.bonus);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
