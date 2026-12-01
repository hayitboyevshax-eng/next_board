import 'package:flutter/material.dart';
import '../game/engine.dart';

const _glyph = {'K': '\u265A', 'Q': '\u265B', 'R': '\u265C', 'B': '\u265D', 'N': '\u265E', 'P': '\u265F'};

// Taxta ranglari
const _chessLight = Color(0xFFEEEED2);
const _chessDark = Color(0xFF769656);
const _checkLight = Color(0xFFF0D9B5);
const _checkDark = Color(0xFFB58863);
const _hiLast = Color(0x88F6F669);
const _hiSel = Color(0xAAF6F669);

class BoardView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final chess = game == 'chess';
    final light = chess ? _chessLight : _checkLight;
    final dark = chess ? _chessDark : _checkDark;
    final check = engine.inCheck ? engine.board.indexOf(engine.whiteToMove ? 'wK' : 'bK') : -1;
    final last = engine.last;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24, offset: Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, cons) {
        final cell = cons.maxWidth / 8;
        return Column(children: [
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
                        onTap: () => onTap(sq),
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
                            if (piece != null)
                              Center(
                                child: AnimatedScale(
                                  scale: sq == selected ? 1.12 : 1.0,
                                  duration: const Duration(milliseconds: 120),
                                  child: chess ? _chessPiece(piece, cell) : _checker(piece, cell),
                                ),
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
        ]);
      }),
    );
  }

  Widget _chessPiece(String p, double cell) {
    final white = p[0] == 'w';
    if (p[1] == 'P') {
      // Pawn glyph falls back to an emoji/symbol font on Android that ignores
      // the text color (renders gray), so draw it as a vector instead.
      return SizedBox(
        width: cell * .84,
        height: cell * .84,
        child: CustomPaint(painter: _PawnPainter(white)),
      );
    }
    return Text(
      '${_glyph[p[1]]}\uFE0E',
      style: TextStyle(
        fontSize: cell * .84,
        height: 1.0,
        color: white ? Colors.white : const Color(0xFF111111),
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
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.35, -.35),
          colors: white
              ? const [Color(0xFFFFFFFF), Color(0xFFD2D2D2)]
              : const [Color(0xFF55555A), Color(0xFF101011)],
        ),
        border: Border.all(color: white ? const Color(0xFF8C8C8C) : Colors.black, width: 2),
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
  const _PawnPainter(this.white);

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
    canvas.drawPath(path, Paint()..color = white ? Colors.white : const Color(0xFF111111));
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
  bool shouldRepaint(_PawnPainter old) => old.white != white;
}
