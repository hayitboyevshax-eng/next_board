import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import 'package:flutter/scheduler.dart';
import '../game/engine.dart';
import '../services/shop_service.dart';

const _glyph = {'K': '\u265A', 'Q': '\u265B', 'R': '\u265C', 'B': '\u265D', 'N': '\u265E', 'P': '\u265F'};

/// Taxta mavzusi: kataklar + shu taxtaga mos donalar rangi.
/// Har yangi o'yinda tasodifiy tanlanadi (shaxmat ham, shashka ham).
class BoardTheme {
  final Color light, dark, white, black;
  const BoardTheme(this.light, this.dark, this.white, this.black);
}

class BoardThemes {
  static const all = <BoardTheme>[
    // yashil (klassik)
    BoardTheme(Color(0xFFE4E3CB), Color(0xFF769656), Color(0xFFF8F6EC), Color(0xFF1B1F16)),
    // okean
    BoardTheme(Color(0xFFDCE6F0), Color(0xFF5B7FA6), Color(0xFFF5FAFF), Color(0xFF14233A)),
    // yong'oq
    BoardTheme(Color(0xFFE8D5B5), Color(0xFF8B5E3C), Color(0xFFFFF3DC), Color(0xFF2A170B)),
    // binafsha
    BoardTheme(Color(0xFFE6DEF0), Color(0xFF7B67A8), Color(0xFFFBF8FF), Color(0xFF241A3D)),
    // atirgul
    BoardTheme(Color(0xFFF0DDE0), Color(0xFFB5707E), Color(0xFFFFF6F7), Color(0xFF3A1620)),
    // kulrang-tun
    BoardTheme(Color(0xFF9097A3), Color(0xFF3A4150), Color(0xFFF2F4F8), Color(0xFF0E1117)),
    // zumrad-dengiz
    BoardTheme(Color(0xFFDDEBE5), Color(0xFF4F8A83), Color(0xFFF4FFFB), Color(0xFF0F2A27)),
    // bordo
    BoardTheme(Color(0xFFEBD9C8), Color(0xFFA0524A), Color(0xFFFFF4EA), Color(0xFF2D0F0E)),
  ];
  static final _rnd = math.Random();
  static BoardTheme random() => all[_rnd.nextInt(all.length)];
}

const _hiLast = Color(0x88F6F669);
const _hiMine = Color(0x995AA0FF); // mening yurishim — ko'k
const _hiOpp = Color(0x99FF4D4D); // raqib yurishi — qizil
const _hiSel = Color(0xAAF6F669);

// ---- Yurish animatsiyasi modeli ----
class _Slide {
  final List<int> path; // yo'l: katakchalar ketma-ketligi (ko'p sakrashda bir nechta)
  final String piece;
  const _Slide(this.path, this.piece);
}

class _Ghost {
  // Yeyilgan dona: [start, end] oralig'ida so'nib yo'qoladi (0..1)
  final int sq;
  final String piece;
  final double start, end;
  const _Ghost(this.sq, this.piece, this.start, this.end);
}

class _Anim {
  final List<_Slide> slides;
  final List<_Ghost> ghosts;
  final Set<int> hidden; // animatsiya paytida statik qatlamda ko'rsatilmaydigan kataklar
  final int? crownSq; // damka bo'lgan katak (toj tushish animatsiyasi)
  const _Anim(this.slides, this.ghosts, this.hidden, {this.crownSq});
}

class BoardView extends StatefulWidget {
  final GameEngine engine;
  final String game;
  final bool flip;
  final int? selected;
  final List<Move> targets;
  final ValueChanged<int> onTap;
  final Set<int> mustFrom; // majburiy olish: yonib turadigan donalar
  final bool mineWhite; // oq donalar "meniki" (ko'k), qora — raqib (qizil)
  const BoardView({
    this.mineWhite = true,
    this.mustFrom = const {},
    required this.engine,
    required this.game,
    required this.flip,
    required this.selected,
    required this.targets,
    required this.onTap,
  });

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with TickerProviderStateMixin {
  // _ctl faqat 0..1 qiymat saqlaydi; vaqtni pastdagi _ticker boshqaradi (kadr tashlab ketilganda ham sakramaslik uchun)
  late final AnimationController _ctl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;
  double _elapsedMs = 0;
  double _totalMs = 520;
  double _moveMs = 520; // shundan keyin (damka bo'lsa) toj tushadi
  static const double _crownMs = 520;
  bool _warm = false; // o'yin boshida shader/glif keshini isitish (birinchi yurish "uchib ketmasligi" uchun)
  Timer? _warmTimer;
  // MUHIM: `late` emas! `late` bo'lsa birinchi marta didUpdateWidget ichida (dvijok allaqachon
  // yurib bo'lgandan keyin) hisoblanib, birinchi yurish animatsiyasiz o'tib ketardi.
  List<String?> _prev = const [];
  int _plies = 0;
  _Anim? _anim;
  final BoardTheme theme = BoardThemes.random(); // bu o'yin uchun tasodifiy taxta

  @override
  void initState() {
    super.initState();
    _prev = List.of(widget.engine.board);
    _plies = widget.engine.plies;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _warm = true);
      _warmTimer = Timer(const Duration(milliseconds: 450), () {
        if (mounted) setState(() => _warm = false);
      });
    });
  }

  void _onTick(Duration d) {
    // Bitta kadrda eng ko'pi bilan ~2 kadr vaqti qo'shiladi: birinchi og'ir kadrdan keyin
    // animatsiya oxiriga sakrab ketmaydi, to'liq davomiyligi bilan ko'rinadi.
    final dt = (d - _lastTick).inMicroseconds / 1000.0;
    _lastTick = d;
    _elapsedMs += dt.clamp(0.0, 34.0);
    final v = (_elapsedMs / _totalMs).clamp(0.0, 1.0);
    _ctl.value = v;
    if (v >= 1.0) {
      _ticker.stop();
      if (mounted) setState(() => _anim = null);
    }
  }

  @override
  void dispose() {
    _warmTimer?.cancel();
    _ticker.dispose();
    _ctl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    final e = widget.engine;
    if (!identical(e, old.engine)) {
      _snap(); // yangi o'yin / ortga qaytarish: animatsiyasiz
      return;
    }
    if (e.plies == _plies) return; // taymer va boshqa qayta chizishlar
    final m = e.last;
    if (e.plies == _plies + 1 && m != null) {
      _start(m); // aynan bitta yurish qo'shildi: animatsiya
    } else {
      _snap();
      return;
    }
    _plies = e.plies;
    _prev = List.of(e.board);
  }

  void _snap() {
    if (_ticker.isActive) _ticker.stop();
    _anim = null;
    _plies = widget.engine.plies;
    _prev = List.of(widget.engine.board);
  }

  int _cheb(int a, int b) =>
      math.max((a ~/ 8 - b ~/ 8).abs(), (a % 8 - b % 8).abs());

  void _start(Move m) {
    final b = _prev;
    final piece = b[m.from];
    if (piece == null) {
      _anim = null;
      return;
    }
    final chess = widget.game == 'chess';
    final slides = <_Slide>[];
    final ghosts = <_Ghost>[];
    final hidden = <int>{m.to};
    List<int> path = [m.from, m.to];
    if (!chess && m.caps.length > 1) path = _jumpPath(m, b);
    slides.add(_Slide(path, piece));

    if (chess) {
      if (b[m.to] != null) ghosts.add(_Ghost(m.to, b[m.to]!, .6, 1.0));
      if (m.ep) {
        final s = (m.from ~/ 8) * 8 + (m.to % 8);
        if (b[s] != null) ghosts.add(_Ghost(s, b[s]!, .5, 1.0));
      }
      if (m.castle) {
        int rf = -1, rt = -1;
        if (m.to == 62) { rf = 63; rt = 61; }
        else if (m.to == 58) { rf = 56; rt = 59; }
        else if (m.to == 6) { rf = 7; rt = 5; }
        else if (m.to == 2) { rf = 0; rt = 3; }
        if (rf >= 0 && b[rf] != null) {
          slides.add(_Slide([rf, rt], b[rf]!));
          hidden.add(rt);
        }
      }
    } else {
      final n = path.length - 1;
      for (int i = 0; i < m.caps.length; i++) {
        final sq = m.caps[i];
        final p = b[sq];
        if (p == null) continue;
        final seg = math.min(i, n - 1);
        ghosts.add(_Ghost(sq, p, (seg + .5) / n, (seg + 1) / n));
      }
    }

    var dist = 0;
    for (int i = 0; i < path.length - 1; i++) {
      dist += _cheb(path[i], path[i + 1]);
    }
    final ms = (200 + 32 * dist).clamp(260, 480).toInt();
    final isMan = piece == piece.toLowerCase();
    final crowned = !chess &&
        isMan &&
        ((piece == 'w' && m.to ~/ 8 == 0) || (piece == 'b' && m.to ~/ 8 == 7) || m.promo != null);
    _anim = _Anim(slides, ghosts, hidden, crownSq: crowned ? m.to : null);
    _moveMs = ms.toDouble();
    _totalMs = ms.toDouble() + (crowned ? _crownMs : 0);
    _elapsedMs = 0;
    _lastTick = Duration.zero;
    _ctl.value = 0;
    if (_ticker.isActive) _ticker.stop();
    _ticker.start();
  }

  // Shashkada ko'p sakrash: oraliq qo'nish kataklarini tiklash (to'g'ri chiziq o'rniga zig-zag)
  List<int> _jumpPath(Move m, List<String?> b) {
    final path = <int>[m.from];
    int pos = m.from;
    for (int i = 0; i < m.caps.length; i++) {
      if (i == m.caps.length - 1) {
        path.add(m.to);
        break;
      }
      final cap = m.caps[i];
      final next = m.caps[i + 1];
      final dr = (cap ~/ 8 - pos ~/ 8).sign;
      final dc = (cap % 8 - pos % 8).sign;
      int land = -1;
      int r = cap ~/ 8 + dr, c = cap % 8 + dc;
      while (r >= 0 && r < 8 && c >= 0 && c < 8) {
        final sq = r * 8 + c;
        if (b[sq] != null && sq != m.from) break;
        if (sq != next && (next ~/ 8 - r).abs() == (next % 8 - c).abs()) {
          land = sq;
          break;
        }
        r += dr;
        c += dc;
      }
      if (land < 0) return [m.from, m.to]; // topilmasa: to'g'ri chiziq
      path.add(land);
      pos = land;
    }
    return path;
  }

  Offset _pos(int sq, double cell) {
    final i = widget.flip ? 63 - sq : sq;
    return Offset((i % 8) * cell, (i ~/ 8) * cell);
  }

  Widget _piece(String p, double cell) =>
      widget.game == 'chess' ? _chessPiece(p, cell) : _checker(p, cell);

  Widget _at(Offset o, double cell, Widget child, {double scale = 1.0, double opacity = 1.0}) {
    Widget w = Center(child: child);
    if (scale != 1.0) w = Transform.scale(scale: scale, child: w);
    if (opacity < 1.0) w = Opacity(opacity: opacity, child: w);
    return Positioned(left: o.dx, top: o.dy, width: cell, height: cell, child: w);
  }

  // Harakatlanayotgan donalar va yeyilayotgan donalar (har kadrda qayta chiziladi)
  List<Widget> _moving(double cell) {
    final a = _anim;
    if (a == null) {
      if (!_warm) return const [];
      // Deyarli ko'rinmas "isitish" donalari: soya/glif/opacity qatlamlari oldindan kompilyatsiya bo'ladi
      final kinds = <String>{for (final p in widget.engine.board) if (p != null) p};
      return [
        for (final p in kinds)
          _at(const Offset(0, 0), cell, _piece(p, cell), scale: 1.08, opacity: 0.02),
      ];
    }
    final chess = widget.game == 'chess';
    final raw = (_ctl.value * _totalMs / _moveMs).clamp(0.0, 1.0); // yurish bosqichi
    final eased = Curves.easeOutCubic.transform(raw);
    final out = <Widget>[];
    for (final g in a.ghosts) {
      final k = ((raw - g.start) / (g.end - g.start)).clamp(0.0, 1.0);
      if (k >= 1.0) continue;
      final fade = Curves.easeIn.transform(k);
      out.add(_at(_pos(g.sq, cell), cell, _piece(g.piece, cell),
          scale: chess ? 1.0 : 1.0 - .35 * fade, opacity: 1.0 - fade));
    }
    for (final s in a.slides) {
      final n = s.path.length - 1;
      final x = eased * n;
      final i = math.min(x.floor(), n - 1);
      final f = x - i;
      final o = Offset.lerp(_pos(s.path[i], cell), _pos(s.path[i + 1], cell), f)!;
      out.add(_at(o, cell, _piece(s.piece, cell),
          scale: chess ? 1.0 : 1.0 + .16 * math.sin(math.pi * eased)));
    }
    final cs = a.crownSq;
    if (cs != null && _totalMs > _moveMs) {
      final k = ((_ctl.value * _totalMs - _moveMs) / _crownMs).clamp(0.0, 1.0);
      if (k > 0) {
        final p0 = _pos(cs, cell);
        final drop = Curves.bounceOut.transform((k / .6).clamp(0.0, 1.0));
        final d = cell * .8;
        out.add(Positioned(
          left: p0.dx,
          top: p0.dy,
          width: cell,
          height: cell,
          child: Stack(alignment: Alignment.center, children: [
            // oltin to'lqin (halqa)
            if (k > .35)
              Opacity(
                opacity: (1 - (k - .35) / .65).clamp(0.0, 1.0),
                child: Container(
                  width: d * (1.0 + .9 * ((k - .35) / .65)),
                  height: d * (1.0 + .9 * ((k - .35) / .65)),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFFFC53D), width: 3),
                    boxShadow: const [BoxShadow(color: Color(0x88FFC53D), blurRadius: 10)],
                  ),
                ),
              ),
            // tepadan tushayotgan toj
            Transform.translate(
              offset: Offset(0, -cell * 1.1 * (1 - drop)),
              child: Opacity(
                opacity: (k * 6).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 1.0 + .5 * (1 - drop),
                  child: SizedBox(width: d * .56, height: d * .46, child: CustomPaint(painter: _CrownPainter())),
                ),
              ),
            ),
          ]),
        ));
      }
    }
    return out;
  }

  // Joyida turgan donalar (animatsiya paytida faqat bir marta quriladi)
  Widget _staticPieces(double cell) {
    final hidden = _anim?.hidden ?? const <int>{};
    final kids = <Widget>[];
    for (int sq = 0; sq < 64; sq++) {
      final p = widget.engine.board[sq];
      if (p == null || hidden.contains(sq)) continue;
      kids.add(Positioned(
        key: ValueKey('pc$sq'),
        left: _pos(sq, cell).dx,
        top: _pos(sq, cell).dy,
        width: cell,
        height: cell,
        child: Center(
          child: AnimatedScale(
            scale: sq == widget.selected ? 1.12 : 1.0,
            duration: const Duration(milliseconds: 120),
            child: _piece(p, cell),
          ),
        ),
      ));
    }
    return Stack(fit: StackFit.expand, children: kids);
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    final game = widget.game;
    final flip = widget.flip;
    final selected = widget.selected;
    final targets = widget.targets;
    final light = theme.light;
    final dark = theme.dark;
    final check = engine.inCheck ? engine.board.indexOf(engine.whiteToMove ? 'wK' : 'bK') : -1;
    final last = engine.last;
    return Container(
      decoration: BoxDecoration(
        boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24, offset: Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, cons) {
        final cell = cons.maxWidth / 8;
        return Stack(children: [
          Positioned.fill(
            child: RepaintBoundary(
            child: Column(children: [
              for (int r = 0; r < 8; r++)
                Expanded(
                  child: Row(children: [
                    for (int c = 0; c < 8; c++)
                      Builder(builder: (context) {
                        final sq = flip ? 63 - (r * 8 + c) : r * 8 + c;
                        final isDark = ((sq ~/ 8) + (sq % 8)) % 2 == 1;
                        final piece = engine.board[sq];
                        Color bg = isDark ? dark : light;
                        final isLast = last != null && (last.from == sq || last.to == sq);
                        if (isLast) {
                          final moverWhite = !engine.whiteToMove;
                          bg = Color.alphaBlend(moverWhite == widget.mineWhite ? _hiMine : _hiOpp, bg);
                        }
                        if (sq == selected) bg = Color.alphaBlend(_hiSel, bg);
                        final tgt = targets.any((m) => m.to == sq);
                        final labelColor = isDark ? light : dark;
                        final labelStyle = TextStyle(
                          fontSize: cell * .17,
                          fontWeight: FontWeight.w800,
                          height: 1.0,
                          color: labelColor,
                        );
                        return Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => widget.onTap(sq),
                            child: Container(
                              color: bg,
                              child: Stack(fit: StackFit.expand, children: [
                                if (sq == check)
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        colors: [Color(0xFFFF3B3B), Color(0x00FF3B3B)],
                                        stops: [.25, .95],
                                      ),
                                    ),
                                  ),
                                if (widget.mustFrom.contains(sq))
                                  Center(child: _PulseRing(size: cell * .92, dim: sq == selected)),
                                if (c == 0)
                                  Positioned(
                                    left: cell * .05,
                                    top: cell * .04,
                                    child: Text('${8 - sq ~/ 8}', style: labelStyle),
                                  ),
                                if (r == 7)
                                  Positioned(
                                    right: cell * .05,
                                    bottom: cell * .04,
                                    child: Text(String.fromCharCode(97 + sq % 8), style: labelStyle),
                                  ),
                                if (tgt)
                                  Center(
                                    child: Container(
                                      width: piece != null ? cell * .92 : cell * .3,
                                      height: piece != null ? cell * .92 : cell * .3,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: piece != null ? Colors.transparent : const Color(0x44000000),
                                        border: piece != null
                                            ? Border.all(color: const Color(0x66000000), width: cell * .08)
                                            : null,
                                      ),
                                    ),
                                  ),
                              ]),
                            ),
                          ),
                        );
                      }),
                  ]),
                ),
            ]),
            ),
          ),
          // Donalar qatlami (bosishlarga xalaqit bermaydi)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ctl,
                child: RepaintBoundary(child: _staticPieces(cell)),
                builder: (context, staticLayer) => Stack(
                  fit: StackFit.expand,
                  children: [staticLayer!, RepaintBoundary(child: Stack(fit: StackFit.expand, children: _moving(cell)))],
                ),
              ),
            ),
          ),
        ]);
      }),
    );
  }

  /// Tanlangan donalar uslubi bo'yicha dona rangi.
  Color _pcol(bool white) {
    // Do'kondan donalar uslubi tanlangan bo'lsa — o'sha, aks holda taxtaga mos rang
    final s = ShopService.active('pieces');
    return white ? (s.c1 ?? theme.white) : (s.c2 ?? theme.black);
  }

  Widget _chessPiece(String p, double cell) {
    final white = p[0] == 'w';
    if (p[1] == 'P') {
      // Pawn glyph falls back to an emoji/symbol font on Android that ignores
      // the text color (renders gray), so draw it as a vector instead.
      return SizedBox(
        width: cell * .84,
        height: cell * .84,
        child: CustomPaint(painter: _PawnPainter(white, _pcol(white))),
      );
    }
    return Text(
      '${_glyph[p[1]]}\uFE0E',
      style: TextStyle(
        fontSize: cell * .84,
        height: 1.0,
        color: _pcol(white),
        shadows: white
            ? const [Shadow(color: Colors.black, blurRadius: 1.5), Shadow(color: Colors.black87, blurRadius: 4)]
            : const [Shadow(color: Colors.white54, blurRadius: 1.5)],
      ),
    );
  }

  Widget _checker(String p, double cell) {
    final white = p.toLowerCase() == 'w';
    final king = p == p.toUpperCase();
    final d = cell * .8;
    final sk = _pcol(white);
    const gold = Color(0xFFFFC53D);
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.35, -.35),
          colors: white
              ? [Color.lerp(sk, Colors.white, .35)!, Color.lerp(sk, Colors.black, .18)!]
              : [Color.lerp(sk, Colors.white, .28)!, Color.lerp(sk, Colors.black, .35)!],
        ),
        border: Border.all(
            color: king
                ? gold
                : (white ? Color.lerp(sk, Colors.black, .5)! : Color.lerp(sk, Colors.white, .4)!),
            width: king ? 3 : 2),
        boxShadow: [
          const BoxShadow(color: Colors.black54, blurRadius: 5, offset: Offset(0, 3)),
          if (king) const BoxShadow(color: Color(0x99FFC53D), blurRadius: 8, spreadRadius: 1),
        ],
      ),
      alignment: Alignment.center,
      child: Container(
        width: d * .74,
        height: d * .74,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: king
                  ? const Color(0xCCFFC53D)
                  : (white ? const Color(0x33000000) : const Color(0x33FFFFFF)),
              width: 1.5),
        ),
        alignment: Alignment.center,
        child: king
            ? SizedBox(
                width: d * .56,
                height: d * .46,
                child: CustomPaint(painter: _CrownPainter()),
              )
            : null,
      ),
    );
  }
}

/// Majburiy olish: donani aylanib yonib turuvchi to'q sariq halqa.
class _PulseRing extends StatefulWidget {
  final double size;
  final bool dim;
  const _PulseRing({required this.size, this.dim = false});
  @override
  State<_PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<_PulseRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = Curves.easeInOut.transform(_c.value);
          final a = widget.dim ? .35 : .55 + .45 * t;
          return Container(
            width: widget.size * (.96 + .06 * t),
            height: widget.size * (.96 + .06 * t),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFFB020).withOpacity(a), width: 3),
              boxShadow: [BoxShadow(color: const Color(0xFFFFB020).withOpacity(a * .6), blurRadius: 8 + 6 * t)],
            ),
          );
        },
      );
}

/// Damka belgisi: toj (qora kontur + oltin rang + qimmatbaho toshlar) — har qanday dona rangida aniq ko'rinadi.
class _CrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset o(double x, double y) => Offset(x * w, y * h);

    final crown = Path()
      ..moveTo(.04 * w, .88 * h)
      ..lineTo(.0 * w, .22 * h)
      ..lineTo(.27 * w, .55 * h)
      ..lineTo(.5 * w, .0 * h)
      ..lineTo(.73 * w, .55 * h)
      ..lineTo(1.0 * w, .22 * h)
      ..lineTo(.96 * w, .88 * h)
      ..close();
    final band = RRect.fromRectAndRadius(
        Rect.fromLTRB(.04 * w, .80 * h, .96 * w, h), Radius.circular(.06 * w));

    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFE27A), Color(0xFFF2A900)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .09
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF3A2A00);

    canvas.drawPath(crown, outline);
    canvas.drawRRect(band, outline);
    canvas.drawPath(crown, fill);
    canvas.drawRRect(band, fill);

    final jewel = Paint()..color = const Color(0xFFD7263D);
    canvas.drawCircle(o(.5, .62), w * .075, jewel);
    final tip = Paint()..color = Colors.white;
    for (final x in [.0, .5, 1.0]) {
      canvas.drawCircle(o(x, x == .5 ? .0 : .22), w * .06, outline);
      canvas.drawCircle(o(x, x == .5 ? .0 : .22), w * .045, tip);
    }
  }

  @override
  bool shouldRepaint(_CrownPainter old) => false;
}

class _PawnPainter extends CustomPainter {
  final bool white;
  final Color fill;
  const _PawnPainter(this.white, this.fill);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset o(double x, double y) => Offset(x * w, y * h);
    Rect rr(double l, double t, double r, double b) => Rect.fromLTRB(l * w, t * h, r * w, b * h);

    Path path = Path()..addOval(Rect.fromCircle(center: o(.5, .27), radius: .15 * w));
    final collar = Path()
      ..addRRect(RRect.fromRectAndRadius(rr(.32, .40, .68, .47), Radius.circular(.035 * w)));
    final body = Path()
      ..moveTo(.41 * w, .46 * h)
      ..quadraticBezierTo(.40 * w, .62 * h, .27 * w, .76 * h)
      ..lineTo(.73 * w, .76 * h)
      ..quadraticBezierTo(.60 * w, .62 * h, .59 * w, .46 * h)
      ..close();
    final base1 = Path()
      ..addRRect(RRect.fromRectAndRadius(rr(.22, .74, .78, .84), Radius.circular(.04 * w)));
    final base2 = Path()
      ..addRRect(RRect.fromRectAndRadius(rr(.16, .83, .84, .92), Radius.circular(.04 * w)));
    for (final part in [collar, body, base1, base2]) {
      path = Path.combine(PathOperation.union, path, part);
    }

    if (white) {
      canvas.drawPath(path.shift(const Offset(0, 1)),
          Paint()..color = Colors.black54..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    }
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .04
        ..strokeJoin = StrokeJoin.round
        ..color = white ? Colors.black : Colors.white54,
    );
  }

  @override
  bool shouldRepaint(_PawnPainter old) => old.white != white || old.fill != fill;
}
