import 'dart:math' as math;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart' show HapticFeedback;
import '../i18n.dart';
import '../services/rank_service.dart';
import '../theme.dart';
import 'common.dart';

// =====================================================================
//  Daraja emblemasi. Daraja oshgan sari emblema ham boyib boradi:
//   1-3  : oddiy olti burchakli qalqon
//   4+   : ichki hoshiya
//   7+   : qanotlar
//   10+  : nur taratadigan (pulsatsiya) aura
//   11+  : aylanuvchi uchqunlar
//   13+  : toj
//   15   : kamalak rangida aylanuvchi hoshiya
// =====================================================================
class RankBadge extends StatefulWidget {
  final Rank rank;
  final double size;
  final bool animated;
  const RankBadge(this.rank, {this.size = 64, this.animated = true, super.key});

  @override
  State<RankBadge> createState() => _RankBadgeState();
}

class _RankBadgeState extends State<RankBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 4));

  bool get _wantAnim => widget.animated && widget.rank.n >= 10 && widget.size >= 48;

  @override
  void initState() {
    super.initState();
    if (_wantAnim) _c.repeat();
  }

  @override
  void didUpdateWidget(RankBadge old) {
    super.didUpdateWidget(old);
    if (_wantAnim && !_c.isAnimating) {
      _c.repeat();
    } else if (!_wantAnim && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final compact = s < 48;
    return SizedBox(
      width: s,
      height: s,
      child: Stack(alignment: Alignment.center, children: [
        RepaintBoundary(
          child: CustomPaint(size: Size(s, s), painter: _BadgePainter(widget.rank, _c, compact)),
        ),
        Icon(widget.rank.icon,
            size: s * (compact ? .42 : .30),
            color: Colors.white,
            shadows: const [Shadow(color: Colors.black45, blurRadius: 4)]),
      ]),
    );
  }
}

class _BadgePainter extends CustomPainter {
  final Rank r;
  final Animation<double> a;
  final bool compact;
  _BadgePainter(this.r, this.a, this.compact) : super(repaint: a);

  Path _hex(Offset c, double R) {
    final p = Path();
    for (int i = 0; i < 6; i++) {
      final ang = -math.pi / 2 + i * math.pi / 3;
      final o = Offset(c.dx + R * math.cos(ang), c.dy + R * math.sin(ang));
      if (i == 0) {
        p.moveTo(o.dx, o.dy);
      } else {
        p.lineTo(o.dx, o.dy);
      }
    }
    p.close();
    return p;
  }

  Path _spark(Offset c, double s) {
    final p = Path()..moveTo(c.dx, c.dy - s);
    p.quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy);
    p.quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s);
    p.quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy);
    p.quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s);
    p.close();
    return p;
  }

  Path _wing(Offset c, double R, double dir) {
    final p = Path();
    final x0 = c.dx + dir * R * .8;
    p.moveTo(x0, c.dy - R * .15);
    p.quadraticBezierTo(c.dx + dir * R * 1.35, c.dy - R * 1.05, c.dx + dir * R * 1.65, c.dy - R * .75);
    p.quadraticBezierTo(c.dx + dir * R * 1.45, c.dy - R * .55, c.dx + dir * R * 1.55, c.dy - R * .3);
    p.quadraticBezierTo(c.dx + dir * R * 1.3, c.dy - R * .25, c.dx + dir * R * 1.38, c.dy + R * .05);
    p.quadraticBezierTo(c.dx + dir * R * 1.15, c.dy + R * .0, c.dx + dir * R * 1.18, c.dy + R * .3);
    p.quadraticBezierTo(c.dx + dir * R * 1.0, c.dy + R * .25, x0, c.dy + R * .3);
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = a.value;
    final c = Offset(size.width / 2, size.height / 2);
    final R = size.width * (compact ? .40 : .29);
    final n = r.n;
    final full = !compact;
    final rect = Rect.fromCircle(center: c, radius: R);

    // aura (10+)
    if (full && n >= 10) {
      final pulse = .5 + .5 * math.sin(t * 2 * math.pi);
      canvas.drawCircle(
        c,
        R * (1.25 + .12 * pulse),
        Paint()
          ..color = r.c1.withOpacity(.20 + .18 * pulse)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * .55),
      );
    }

    // qanotlar (7+)
    if (full && n >= 7) {
      for (final dir in const [-1.0, 1.0]) {
        final w = _wing(c, R, dir);
        canvas.drawPath(
          w,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [r.c1.withOpacity(.95), r.c2.withOpacity(.85)],
            ).createShader(Rect.fromLTWH(c.dx - R * 1.7, c.dy - R, R * 3.4, R * 1.5)),
        );
        canvas.drawPath(
          w,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = R * .05
            ..strokeJoin = StrokeJoin.round
            ..color = Colors.white.withOpacity(.7),
        );
      }
    }

    // qalqon
    final hex = _hex(c, R);
    canvas.drawPath(
      hex.shift(Offset(0, R * .08)),
      Paint()
        ..color = Colors.black54
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * .12),
    );
    canvas.drawPath(
      hex,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [r.c1, r.c2],
        ).createShader(rect),
    );

    // yaltiroqlik (yuqori yarmi)
    canvas.save();
    canvas.clipPath(hex);
    canvas.drawRect(
      Rect.fromLTWH(c.dx - R, c.dy - R, R * 2, R * 1.05),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withOpacity(.42), Colors.white.withOpacity(0)],
        ).createShader(Rect.fromLTWH(c.dx - R, c.dy - R, R * 2, R * 1.05)),
    );
    canvas.restore();

    // hoshiya
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = R * .13
      ..strokeJoin = StrokeJoin.round;
    if (n == 15) {
      borderPaint.shader = SweepGradient(
        colors: const [
          Color(0xFFFF5E5E), Color(0xFFFFD24D), Color(0xFF5CFF9B),
          Color(0xFF4DD8FF), Color(0xFF8A6BFF), Color(0xFFFF5EE0), Color(0xFFFF5E5E),
        ],
        transform: GradientRotation(t * 2 * math.pi),
      ).createShader(rect.inflate(R * .1));
    } else {
      borderPaint.color = Color.lerp(r.c1, Colors.white, .65)!;
    }
    canvas.drawPath(hex, borderPaint);

    // ichki hoshiya (4+)
    if (n >= 4) {
      canvas.drawPath(
        _hex(c, R * .74),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = R * .05
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withOpacity(.4),
      );
    }

    // toj (13+)
    if (full && n >= 13) {
      final y1 = c.dy - R * .88, y2 = c.dy - R * 1.5;
      final cr = Path()
        ..moveTo(c.dx - R * .5, y1)
        ..lineTo(c.dx - R * .58, y2)
        ..lineTo(c.dx - R * .26, y1 - R * .26)
        ..lineTo(c.dx, y2 - R * .12)
        ..lineTo(c.dx + R * .26, y1 - R * .26)
        ..lineTo(c.dx + R * .58, y2)
        ..lineTo(c.dx + R * .5, y1)
        ..close();
      canvas.drawPath(
        cr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF0A0), Color(0xFFE2A21A)],
          ).createShader(Rect.fromLTWH(c.dx - R * .6, y2 - R * .15, R * 1.2, R * .8)),
      );
      canvas.drawPath(
        cr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = R * .05
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF7A5200),
      );
    }

    // aylanuvchi uchqunlar (11+)
    if (full && n >= 11) {
      for (int i = 0; i < 4; i++) {
        final ang = t * 2 * math.pi + i * math.pi / 2;
        final pos = Offset(c.dx + math.cos(ang) * R * 1.55, c.dy + math.sin(ang) * R * 1.2);
        final tw = .55 + .45 * math.sin(t * 6 * math.pi + i * 1.7);
        canvas.drawPath(
          _spark(pos, R * .2 * tw),
          Paint()..color = Colors.white.withOpacity(.55 + .4 * tw),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BadgePainter old) => old.r.n != r.n || old.compact != compact;
}

// =====================================================================
//  Kichik "chip": emblema + daraja nomi (ism yonida)
// =====================================================================
class RankChip extends StatelessWidget {
  final Rank rank;
  final double height;
  const RankChip(this.rank, {this.height = 26, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: EdgeInsets.only(left: 2, right: height * .38),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height),
        gradient: LinearGradient(colors: [rank.c1.withOpacity(.28), rank.c2.withOpacity(.28)]),
        border: Border.all(color: rank.c1.withOpacity(.7), width: 1),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        RankBadge(rank, size: height, animated: false),
        const SizedBox(width: 3),
        Text(rank.name,
            style: TextStyle(
                fontSize: height * .46, fontWeight: FontWeight.w800, color: C.ink, height: 1.0)),
      ]),
    );
  }
}

// =====================================================================
//  3 ta yulduz qatori (11..15-darajalar). [lit] — yig'ilgan yulduzlar,
//  [popIndex] — hozirgina yig'ilgan yulduz (pop animatsiya bilan chiqadi).
// =====================================================================
class RankStarsRow extends StatelessWidget {
  final int lit;
  final Color color;
  final double size;
  final int popIndex;
  const RankStarsRow(this.lit, this.color, {this.size = 22, this.popIndex = -1, super.key});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (int i = 0; i < RankService.tierStars; i++)
        Padding(
          padding: EdgeInsets.only(right: i == RankService.tierStars - 1 ? 0 : 4),
          child: i == popIndex && i < lit
              ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.elasticOut,
                  builder: (c, v, _) => Transform.scale(
                      scale: .4 + .6 * v + .35 * (1 - (2 * v - 1).abs()).clamp(0.0, 1.0).toDouble(),
                      child: Icon(Icons.star_rounded, size: size, color: color, shadows: [
                        Shadow(color: color.withOpacity(.9), blurRadius: 12),
                      ])),
                )
              : Icon(Icons.star_rounded,
                  size: size,
                  color: i < lit ? color : C.card2,
                  shadows: i < lit ? [Shadow(color: color.withOpacity(.6), blurRadius: 8)] : null),
        ),
    ]);
  }
}

// =====================================================================
//  Keyingi darajagacha progress. 11+ darajalarda — 3 yulduzli ko'rinish.
// =====================================================================
class RankProgress extends StatelessWidget {
  final int stars;
  final int? prevStars; // oldingi yulduzlar (yangi yig'ilgan yulduzni ko'rsatish uchun)
  const RankProgress(this.stars, {this.prevStars, super.key});

  @override
  Widget build(BuildContext context) {
    final r = RankService.of(stars);
    final nx = RankService.next(r);
    final p = RankService.progress(stars);
    if (RankService.hasTiers(r)) {
      final lit = RankService.tiers(stars);
      int pop = -1;
      if (prevStars != null && RankService.of(prevStars!).n == r.n) {
        final before = RankService.tiers(prevStars!);
        if (lit > before) pop = lit - 1;
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(nx == null ? 'Eng yuqori daraja!' : 'Keyingi: ${nx.name}',
                style: TextStyle(color: C.muted, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
          RankStarsRow(lit, r.c1, size: 22, popIndex: pop),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          for (int i = 0; i < RankService.tierStars; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 8,
                  color: C.card2,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: ((p * RankService.tierStars) - i).clamp(0.0, 1.0).toDouble(),
                    child: Container(
                        decoration: BoxDecoration(gradient: LinearGradient(colors: [r.c1, r.c2]))),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Text(nx == null ? 'Eng yuqori daraja!' : 'Keyingi: ${nx.name}',
              style: TextStyle(color: C.muted, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
        Text(nx == null ? '$stars \u2B50' : '$stars / ${nx.stars} \u2B50',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 10,
          color: C.card2,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: p == 0 ? 0.02 : p,
            child: Container(
              decoration: BoxDecoration(gradient: LinearGradient(colors: [r.c1, r.c2])),
            ),
          ),
        ),
      ),
    ]);
  }
}

// =====================================================================
//  Profil kartasi: katta emblema + nom + progress; bosilsa "Darajalar" ochiladi
// =====================================================================
class RankCard extends StatelessWidget {
  final int stars;
  const RankCard(this.stars, {super.key});

  @override
  Widget build(BuildContext context) {
    final r = RankService.of(stars);
    return GestureDetector(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => RanksScreen(stars: stars))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 12, 14, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [r.c1.withOpacity(.22), r.c2.withOpacity(.10)],
          ),
          border: Border.all(color: r.c1.withOpacity(.55), width: 1.2),
        ),
        child: Row(children: [
          RankBadge(r, size: 92),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r.n}-daraja', style: TextStyle(color: C.muted, fontSize: 12, fontWeight: FontWeight.w700)),
              Text(r.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              RankProgress(stars),
              const SizedBox(height: 8),
              Row(children: [
                Text('Barcha darajalar', style: TextStyle(color: r.c1, fontSize: 12, fontWeight: FontWeight.w700)),
                Icon(Icons.chevron_right_rounded, size: 16, color: r.c1),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

// =====================================================================
//  Barcha 15 daraja ro'yxati
// =====================================================================
class RanksScreen extends StatefulWidget {
  final int stars;
  const RanksScreen({required this.stars, super.key});

  @override
  State<RanksScreen> createState() => _RanksScreenState();
}

class _RanksScreenState extends State<RanksScreen> {
  late final ScrollController _sc;

  @override
  void initState() {
    super.initState();
    final cur = RankService.of(widget.stars).n;
    _sc = ScrollController(initialScrollOffset: math.max(0.0, (cur - 2) * 104.0));
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  static const _gray = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final cur = RankService.of(widget.stars);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: TopBar('Darajalar')),
          Expanded(
            child: ListView.builder(
              controller: _sc,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: RankService.all.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                        'Darajalar yulduzlar (⭐) soniga qarab beriladi. Onlayn g‘alaba — 8 ⭐, kompyuterga qarshi g‘alaba — 2 ⭐. '
                        'Yangi darajaga yetganingizda tanga mukofoti olasiz.',
                        style: TextStyle(color: C.muted, fontSize: 13, height: 1.35)),
                  );
                }
                final r = RankService.all[i - 1];
                final done = widget.stars >= r.stars;
                final isCur = r.n == cur.n;
                Widget badge = RankBadge(r, size: 76, animated: done);
                if (!done) {
                  badge = Opacity(
                    opacity: .55,
                    child: ColorFiltered(colorFilter: _gray, child: badge),
                  );
                }
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: done
                        ? LinearGradient(colors: [r.c1.withOpacity(.20), r.c2.withOpacity(.08)])
                        : null,
                    color: done ? null : C.card,
                    border: Border.all(
                        color: isCur ? r.c1 : (done ? r.c1.withOpacity(.35) : C.line),
                        width: isCur ? 2 : 1),
                  ),
                  child: Row(children: [
                    badge,
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(
                            child: Text('${r.n}. ${r.name}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: done ? C.ink : C.muted)),
                          ),
                          if (isCur) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                  color: r.c1, borderRadius: BorderRadius.circular(8)),
                              child: const Text('Siz',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.black87)),
                            ),
                          ],
                        ]),
                        const SizedBox(height: 2),
                        Text(r.stars == 0 ? 'Boshlang‘ich daraja' : '${r.stars} \u2B50 kerak',
                            style: TextStyle(color: C.muted, fontSize: 12)),
                        if (RankService.hasTiers(r)) ...[
                          const SizedBox(height: 4),
                          RankStarsRow(
                              isCur ? RankService.tiers(widget.stars) : (done ? 3 : 0), r.c1,
                              size: 18),
                        ],
                        const SizedBox(height: 4),
                        Text(r.perk,
                            style: TextStyle(
                                fontSize: 12,
                                height: 1.3,
                                color: done ? C.soft : C.muted)),
                      ]),
                    ),
                    Icon(done ? Icons.check_circle_rounded : Icons.lock_rounded,
                        color: done ? r.c1 : C.muted, size: 22),
                  ]),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

// =====================================================================
//  "Yangi daraja!" — g'alabadan keyin chiqadigan katta bayram oynasi.
//  Ketma-ketlik: (oldingi darajaning 3 yulduzi yonadi) → yorug' chaqnash →
//  emblema zarb bilan paydo bo'ladi (to'lqin halqalari, nurlar, uchqunlar) →
//  sarlavha, nom, mukofot tanga sanog'i bilan.
// =====================================================================
Future<void> showRankUp(BuildContext context, Rank r, int bonus) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'rank',
    barrierColor: Colors.black.withOpacity(.92),
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (c, _, __) => _RankUpView(r, bonus),
    transitionBuilder: (c, anim, _, child) => FadeTransition(opacity: anim, child: child),
  );
}

class _RankUpView extends StatefulWidget {
  final Rank r;
  final int bonus;
  const _RankUpView(this.r, this.bonus);

  @override
  State<_RankUpView> createState() => _RankUpViewState();
}

class _RankUpViewState extends State<_RankUpView> with TickerProviderStateMixin {
  // Bosh vaqt chizig'i (bir marta) va doimiy aylanuvchi nurlar uchun ikkinchi controller
  late final AnimationController _t =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();

  late final Rank? _prev = widget.r.n > 1 ? RankService.all[widget.r.n - 2] : null;
  // Oldingi daraja 3 yulduzli bo'lgan bo'lsa — avval o'sha 3 yulduz yonadi
  bool get _starPhase => _prev != null && RankService.hasTiers(_prev!);
  // Boshlanish kechikishi (yulduz bosqichi bo'lmasa, tezroq chiqadi)
  double get _k => _starPhase ? 0.0 : -0.22;

  Interval _iv(double a, double b, [Curve c = Curves.easeOut]) =>
      Interval((a + _k).clamp(0.0, 1.0).toDouble(), (b + _k).clamp(0.0, 1.0).toDouble(), curve: c);

  @override
  void initState() {
    super.initState();
    _t.forward();
    final flashMs = (5200 * (0.30 + _k)).round();
    Future.delayed(Duration(milliseconds: flashMs), () => HapticFeedback.heavyImpact());
    Future.delayed(Duration(milliseconds: flashMs + 450), () => HapticFeedback.mediumImpact());
  }

  @override
  void dispose() {
    _t.dispose();
    _loop.dispose();
    super.dispose();
  }

  double _p(Interval iv) => iv.transform(_t.value);

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final h = MediaQuery.of(context).size.height;
    final badgeSize = math.min(240.0, h * .33);
    final tiered = RankService.hasTiers(r);
    return Material(
      color: Colors.transparent,
      child: AnimatedBuilder(
        animation: Listenable.merge([_t, _loop]),
        builder: (context, _) {
          final flash = 1 - ((_t.value - (0.30 + _k)).abs() / .08).clamp(0.0, 1.0).toDouble();
          final appear = _p(_iv(.30, .56, Curves.elasticOut));
          final fade = (double v) => v.clamp(0.0, 1.0).toDouble();
          return Stack(children: [
            // orqa fon nuri + aylanuvchi nurlar
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: fade(_p(_iv(.28, .45))),
                  child: CustomPaint(painter: _RaysPainter(r, _loop.value)),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -.25),
                    radius: .95,
                    colors: [r.c1.withOpacity(.34 * fade(_p(_iv(.28, .5)))), Colors.transparent],
                  ),
                ),
              ),
            ),
            // zarba to'lqinlari + portlash zarralari
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _BurstPainter(r, fade((_t.value - (0.30 + _k)) / .55), const Alignment(0, -.25)),
                ),
              ),
            ),
            Positioned.fill(child: IgnorePointer(child: Opacity(
              opacity: fade(_p(_iv(.32, .42))), child: _Confetti(r)))),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Column(children: [
                  const Spacer(flex: 2),
                  // oldingi darajaning 3 yulduzi (faqat 12..15-darajaga o'tishda)
                  SizedBox(
                    height: 44,
                    child: _starPhase
                        ? Opacity(
                            opacity: 1 - fade(_p(_iv(.28, .36))),
                            child: _OldStars(_prev!, _t.value),
                          )
                        : null,
                  ),
                  Transform.scale(
                    scale: appear,
                    child: Transform.rotate(
                      angle: (1 - appear.clamp(0.0, 1.0).toDouble()) * -.6,
                      child: Opacity(
                        opacity: fade(_p(_iv(.30, .36))),
                        child: RankBadge(r, size: badgeSize),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _slide(_p(_iv(.46, .60)), -18,
                      const Text('YANGI DARAJA!',
                          style: TextStyle(
                              fontSize: 15,
                              letterSpacing: 4,
                              fontWeight: FontWeight.w800,
                              color: Colors.white70))),
                  const SizedBox(height: 6),
                  _slide(
                      _p(_iv(.54, .70, Curves.easeOutBack)),
                      24,
                      ShaderMask(
                        shaderCallback: (rect) => LinearGradient(
                          colors: [r.c1, Colors.white, r.c1],
                          stops: [
                            (_loop.value * 2 - .3).clamp(0.0, 1.0).toDouble(),
                            (_loop.value * 2).clamp(0.0, 1.0).toDouble(),
                            (_loop.value * 2 + .3).clamp(0.0, 1.0).toDouble(),
                          ],
                        ).createShader(rect),
                        blendMode: BlendMode.srcIn,
                        child: Text(r.name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 44, fontWeight: FontWeight.w900, color: Colors.white)),
                      )),
                  const SizedBox(height: 4),
                  _slide(_p(_iv(.60, .74)), 12,
                      Text('${r.n}-daraja',
                          style: const TextStyle(color: Colors.white60, fontWeight: FontWeight.w600))),
                  if (tiered) ...[
                    const SizedBox(height: 12),
                    _slide(_p(_iv(.64, .78)), 12, RankStarsRow(0, r.c1, size: 30)),
                    const SizedBox(height: 4),
                    _slide(
                        _p(_iv(.66, .80)),
                        0,
                        Text(
                            RankService.next(r) == null
                                ? 'Eng yuqori daraja!'
                                : 'Keyingi darajaga o‘tish uchun 3 ta ⭐ to‘plang',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white54, fontSize: 12))),
                  ],
                  const SizedBox(height: 14),
                  _slide(_p(_iv(.68, .82)), 12,
                      Text(r.perk,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.35))),
                  if (widget.bonus > 0) ...[
                    const SizedBox(height: 16),
                    Builder(builder: (_) {
                      final v = _p(_iv(.74, .94, Curves.easeOutCubic));
                      return Transform.scale(
                        scale: .8 + .2 * v + .15 * (1 - (2 * v - 1).abs()),
                        child: Opacity(
                          opacity: fade(v * 3),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            const Icon(Icons.monetization_on_rounded,
                                color: Color(0xFFFFD24D), size: 32),
                            const SizedBox(width: 8),
                            Text('+${(widget.bonus * v).round()}',
                                style: const TextStyle(
                                    fontSize: 30, fontWeight: FontWeight.w900, color: Color(0xFFFFD24D))),
                          ]),
                        ),
                      );
                    }),
                  ],
                  const Spacer(flex: 2),
                  Opacity(
                    opacity: fade(_p(_iv(.80, .92))),
                    child: IgnorePointer(
                      ignoring: _p(_iv(.80, .92)) < .6,
                      child: WhiteButton('Davom etish', () => Navigator.of(context).pop()),
                    ),
                  ),
                  const SizedBox(height: 20),
                ]),
              ),
            ),
            // chaqnash
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(color: Colors.white.withOpacity(.85 * flash)),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _slide(double v, double dy, Widget child) => Opacity(
        opacity: v.clamp(0.0, 1.0).toDouble(),
        child: Transform.translate(offset: Offset(0, (1 - v) * dy), child: child),
      );
}

/// Oldingi darajaning 3 yulduzi ketma-ket yonadi (3/3 → keyingi daraja)
class _OldStars extends StatelessWidget {
  final Rank prev;
  final double t; // 0..1 bosh vaqt chizig'i
  const _OldStars(this.prev, this.t);

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (int i = 0; i < 3; i++)
        Builder(builder: (_) {
          final v = Interval(.03 + i * .07, .03 + i * .07 + .09, curve: Curves.elasticOut).transform(t);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Transform.scale(
              scale: .5 + .7 * v,
              child: Icon(Icons.star_rounded,
                  size: 38,
                  color: Color.lerp(C.card2, prev.c1, v.clamp(0.0, 1.0).toDouble()),
                  shadows: [Shadow(color: prev.c1.withOpacity(.9 * v.clamp(0.0, 1.0)), blurRadius: 16)]),
            ),
          );
        }),
    ]);
  }
}

/// Orqada aylanuvchi yorug' nurlar
class _RaysPainter extends CustomPainter {
  final Rank r;
  final double t;
  _RaysPainter(this.r, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .375);
    final rad = size.height * .8;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [r.c1.withOpacity(.38), r.c1.withOpacity(0)],
      ).createShader(Rect.fromCircle(center: c, radius: rad));
    const n = 14;
    for (int i = 0; i < n; i++) {
      final a0 = t * 2 * math.pi + i * 2 * math.pi / n;
      final w = math.pi / n * .55;
      final p = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + rad * math.cos(a0 - w), c.dy + rad * math.sin(a0 - w))
        ..lineTo(c.dx + rad * math.cos(a0 + w), c.dy + rad * math.sin(a0 + w))
        ..close();
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.t != t;
}

/// Emblema paydo bo'lganda: kengayuvchi to'lqin halqalari va markazdan otilgan zarralar
class _BurstPainter extends CustomPainter {
  final Rank r;
  final double k; // 0..1
  final Alignment where;
  _BurstPainter(this.r, this.k, this.where);

  @override
  void paint(Canvas canvas, Size size) {
    if (k <= 0 || k >= 1) return;
    final c = Offset(size.width / 2, size.height * .375);
    final maxR = size.width * .9;
    for (int i = 0; i < 3; i++) {
      final kk = ((k - i * .12) / .7).clamp(0.0, 1.0).toDouble();
      if (kk <= 0 || kk >= 1) continue;
      canvas.drawCircle(
        c,
        maxR * Curves.easeOutCubic.transform(kk),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * (1 - kk) + 1
          ..color = Color.lerp(r.c1, Colors.white, .4)!.withOpacity(.75 * (1 - kk)),
      );
    }
    final rnd = math.Random(11);
    final cols = [r.c1, Colors.white, const Color(0xFFFFD24D), r.c2];
    for (int i = 0; i < 40; i++) {
      final ang = rnd.nextDouble() * 2 * math.pi;
      final sp = size.width * (.35 + rnd.nextDouble() * .6);
      final d = sp * Curves.easeOutCubic.transform(k);
      final pos = Offset(c.dx + math.cos(ang) * d, c.dy + math.sin(ang) * d + 90 * k * k);
      final sz = (3 + rnd.nextDouble() * 5) * (1 - k * .6);
      canvas.drawCircle(pos, sz,
          Paint()..color = cols[i % cols.length].withOpacity((1 - k).clamp(0.0, 1.0).toDouble()));
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.k != k;
}

/// Tushib turuvchi konfetti (yengil: bitta CustomPaint, bitta controller)
class _Confetti extends StatefulWidget {
  final Rank r;
  const _Confetti(this.r);

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _ConfettiPainter(widget.r, _c)));
}

class _ConfettiPainter extends CustomPainter {
  final Rank r;
  final Animation<double> a;
  _ConfettiPainter(this.r, this.a) : super(repaint: a);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    final cols = [r.c1, r.c2, Colors.white, const Color(0xFFFFD24D)];
    for (int i = 0; i < 70; i++) {
      final x = rnd.nextDouble() * size.width;
      final speed = .6 + rnd.nextDouble() * .9;
      final phase = rnd.nextDouble();
      final sway = (rnd.nextDouble() - .5) * 40;
      final sz = 4 + rnd.nextDouble() * 5;
      final col = cols[i % cols.length];
      final k = (a.value * speed + phase) % 1.0;
      final y = -20 + k * (size.height + 40);
      final dx = x + math.sin(k * 6 + i) * sway;
      canvas.save();
      canvas.translate(dx, y);
      canvas.rotate(k * 10 + i);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: sz, height: sz * 1.6),
        Paint()..color = col.withOpacity(.9),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.r.n != r.n;
}
