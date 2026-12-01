import 'package:flutter/material.dart';
import '../game/engine.dart';

const _glyph = {'K': '\u265A', 'Q': '\u265B', 'R': '\u265C', 'B': '\u265D', 'N': '\u265E', 'P': '\u265F'};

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
    final light = chess ? const Color(0xFFD6D6D6) : const Color(0xFFCFCFCF);
    final dark = chess ? const Color(0xFF55555A) : const Color(0xFF3A3A3F);
    final check = engine.inCheck ? engine.board.indexOf(engine.whiteToMove ? 'wK' : 'bK') : -1;
    final last = engine.last;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16)],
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
                    if (isLast) bg = Color.alphaBlend(const Color(0x55FFC53D), bg);
                    if (sq == selected) bg = Color.alphaBlend(const Color(0x99FFC53D), bg);
                    if (sq == check) bg = Color.alphaBlend(const Color(0xAAEF4444), bg);
                    final tgt = targets.any((m) => m.to == sq);
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onTap(sq),
                        child: Container(
                          color: bg,
                          alignment: Alignment.center,
                          child: Stack(alignment: Alignment.center, children: [
                            if (piece != null)
                              chess ? _chessPiece(piece, cell) : _checker(piece, cell),
                            if (tgt)
                              Container(
                                width: piece != null ? cell * .86 : cell * .3,
                                height: piece != null ? cell * .86 : cell * .3,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: piece != null ? Colors.transparent : const Color(0xAA34D399),
                                  border: piece != null
                                      ? Border.all(color: const Color(0xCC34D399), width: 3)
                                      : null,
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
    return Container(
      width: cell * .78,
      height: cell * .78,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.3, -.3),
          colors: white
              ? const [Color(0xFFFFFFFF), Color(0xFFBDBDBD)]
              : const [Color(0xFF5A5A5F), Color(0xFF0F0F10)],
        ),
        border: Border.all(color: white ? Colors.white70 : Colors.black, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 2))],
      ),
      alignment: Alignment.center,
      child: king
          ? Icon(Icons.workspace_premium_rounded,
              size: cell * .46, color: white ? const Color(0xFF8A6A00) : const Color(0xFFFFC53D))
          : null,
    );
  }
}
