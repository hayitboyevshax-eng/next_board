import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../game/engine.dart';
import '../services/shop_service.dart';

const _glyph = {'K': '\u265A', 'Q': '\u265B', 'R': '\u265C', 'B': '\u265D', 'N': '\u265E', 'P': '\u265F'};

// Taxta ranglari
const _chessLight = Color(0xFFE4E3CB);
const _chessDark = Color(0xFF769656);
const _checkLight = Color(0xFFE6D2AE);
const _checkDark = Color(0xFFB58863);
const _hiLast = Color(0x88F6F669);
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
  const _Anim(this.slides, this.ghosts, this.hidden);
}

class BoardView extends StatefulWidget {
  final GameEngine engine;
  final String game;
  final bool flip;
  final int? selected;
  final List<Move> targets;
  final ValueChanged<int> onTap;
  const BoardView({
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

class _BoardViewState extends State<BoardView> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
  late List<String?> _prev = List.of(widget.engine.board);
  late int _plies = widget.engine.plies;
  _Anim? _anim;

  @override
  void initState() {
    super.initState();
    _ctl.addStatusListener((st) {
      if (st == AnimationStatus.completed && mounted) setState(() => _anim = null);
    });
  }

  @override
  void dispose() {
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
    _ctl.stop();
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
      if (b[m.to] != null) ghosts.add(_Ghost(m.to, b[m.to]!, .55, 1.0));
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
    final ms = (170 + 35 * dist).clamp(240, 950).toInt();
    _anim = _Anim(slides, ghosts, hidden);
    _ctl.duration = Duration(milliseconds: ms);
    _ctl.forward(from: 0);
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
    if (a == null) return const [];
    final raw = _ctl.value;
    final eased = Curves.easeInOutCubic.transform(raw);
    final out = <Widget>[];
    for (final g in a.ghosts) {
      final k = ((raw - g.start) / (g.end - g.start)).clamp(0.0, 1.0);
      if (k >= 1.0) continue;
      out.add(_at(_pos(g.sq, cell), cell, _piece(g.piece, cell),
          scale: 1.0 - .3 * k, opacity: 1.0 - k));
    }
    for (final s in a.slides) {
      final n = s.path.length - 1;
      final x = eased * n;
      final i = math.min(x.floor(), n - 1);
      final f = x - i;
      final o = Offset.lerp(_pos(s.path[i], cell), _pos(s.path[i + 1], cell), f)!;
      out.add(_at(o, cell, _piece(s.piece, cell), scale: 1.0 + .16 * math.sin(math.pi * eased)));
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
    final chess = game == 'chess';
    final light = chess ? _chessLight : _checkLight;
    final dark = chess ? _chessDark : _checkDark;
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
                        if (isLast) bg = Color.alphaBlend(_hiLast, bg);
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
          // Donalar qatlami (bosishlarga xalaqit bermaydi)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ctl,
                child: _staticPieces(cell),
                builder: (context, staticLayer) => Stack(
                  fit: StackFit.expand,
                  children: [staticLayer!, ..._moving(cell)],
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
    final s = ShopService.active('pieces');
    return white ? (s.c1 ?? Colors.white) : (s.c2 ?? const Color(0xFF111111));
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
    final ps = ShopService.active('pieces');
    final sk = white ? ps.c1 : ps.c2;
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.35, -.35),
          colors: sk == null
              ? (white
                  ? const [Color(0xFFF1EFE9), Color(0xFFCFCDC6)]
                  : const [Color(0xFF55555A), Color(0xFF101011)])
              : (white
                  ? [Color.lerp(sk, Colors.white, .35)!, Color.lerp(sk, Colors.black, .15)!]
                  : [Color.lerp(sk, Colors.white, .25)!, Color.lerp(sk, Colors.black, .35)!]),
        ),
        border: Border.all(
            color: sk != null
                ? Color.lerp(sk, Colors.black, .45)!
                : (white ? const Color(0xFF8C8C8C) : Colors.black),
            width: 2),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 5, offset: Offset(0, 3))],
      ),
      alignment: Alignment.center,
      child: Container(
        width: d * .68,
        height: d * .68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: white ? const Color(0x33000000) : const Color(0x33FFFFFF), width: 1.5),
        ),
        alignment: Alignment.center,
        child: king
            ? Icon(Icons.workspace_premium_rounded,
                size: d * .42, color: white ? const Color(0xFF8A6A00) : const Color(0xFFFFC53D))
            : null,
      ),
    );
  }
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
