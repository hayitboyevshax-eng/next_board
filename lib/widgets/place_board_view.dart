import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../game/engine.dart';
import '../game/games.dart';
import '../game/place_engines.dart';
import '../theme.dart';

/// Reversi, 4 qatorga va Gomoku taxtalari.
/// [onTap] — Reversi/Gomoku'da katak raqami, 4 qatorga'da ustun raqami.
class PlaceBoardView extends StatelessWidget {
  final PlaceEngine engine;
  final String game;
  final List<Move> hints;
  final ValueChanged<int> onTap;
  const PlaceBoardView({
    super.key,
    required this.engine,
    required this.game,
    required this.onTap,
    this.hints = const [],
  });

  static Widget disc(Color c, double size, {bool ring = false, bool dot = false}) {
    final light = Color.lerp(c, Colors.white, .35)!;
    final dark = Color.lerp(c, Colors.black, .18)!;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(center: const Alignment(-.3, -.35), radius: .95, colors: [light, dark]),
        border: ring ? Border.all(color: C.gold, width: 3) : null,
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: dot
          ? Center(
              child: Container(
                width: size * .22,
                height: size * .22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.computeLuminance() > .5 ? Colors.black54 : Colors.white70,
                ),
              ),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = gameInfo(game);
    final rows = engine.rows, cols = engine.cols;
    return LayoutBuilder(builder: (context, cons) {
      final w = cons.maxWidth;
      final cw = w / cols;
      final h = cw * rows;
      Color colorOf(String p) => p == 'w' ? info.firstColor : info.secondColor;
      Widget body;
      switch (game) {
        case 'connect4':
          body = _connect4(cw, colorOf);
          break;
        case 'gomoku':
          body = _gomoku(cw, colorOf);
          break;
        default:
          body = _reversi(cw, colorOf);
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final c = (d.localPosition.dx / cw).floor().clamp(0, cols - 1).toInt();
          final r = (d.localPosition.dy / cw).floor().clamp(0, rows - 1).toInt();
          onTap(game == 'connect4' ? c : r * cols + c);
        },
        child: Container(
          width: w,
          height: h,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            boxShadow: [BoxShadow(color: Colors.black87, blurRadius: 24, offset: Offset(0, 8))],
          ),
          child: body,
        ),
      );
    });
  }

  // ---------------- Reversi ----------------
  Widget _reversi(double cw, Color Function(String) colorOf) {
    final b = engine.board;
    return Stack(children: [
      Positioned.fill(
        child: CustomPaint(painter: _GridPainter(8, 8, const Color(0xFF2E7D4F), const Color(0x66000000))),
      ),
      for (int i = 0; i < 64; i++)
        if (b[i] != null)
          Positioned(
            key: ValueKey('r$i'),
            left: (i % 8) * cw,
            top: (i ~/ 8) * cw,
            width: cw,
            height: cw,
            child: Padding(
              padding: EdgeInsets.all(cw * .09),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, anim) => ScaleTransition(
                    scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack), child: child),
                child: KeyedSubtree(
                  key: ValueKey(b[i]),
                  child: disc(colorOf(b[i]!), cw * .82, dot: i == engine.lastCell),
                ),
              ),
            ),
          ),
      for (final m in hints)
        Positioned(
          key: ValueKey('h${m.to}'),
          left: (m.to % 8) * cw,
          top: (m.to ~/ 8) * cw,
          width: cw,
          height: cw,
          child: Center(
            child: Container(
              width: cw * .24,
              height: cw * .24,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x88FFFFFF)),
            ),
          ),
        ),
    ]);
  }

  // ---------------- 4 qatorga ----------------
  Widget _connect4(double cw, Color Function(String) colorOf) {
    final b = engine.board;
    return Stack(clipBehavior: Clip.hardEdge, children: [
      Positioned.fill(child: CustomPaint(painter: _C4Painter(6, 7))),
      for (int i = 0; i < 42; i++)
        if (b[i] != null)
          Positioned(
            key: ValueKey('c$i'),
            left: (i % 7) * cw,
            top: (i ~/ 7) * cw,
            width: cw,
            height: cw,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: -(i ~/ 7 + 1.0), end: 0.0),
              duration: Duration(milliseconds: 260 + 70 * (i ~/ 7)),
              curve: Curves.bounceOut,
              builder: (c, v, child) => Transform.translate(offset: Offset(0, v * cw), child: child),
              child: Padding(
                padding: EdgeInsets.all(cw * .1),
                child: disc(colorOf(b[i]!), cw * .8,
                    ring: engine.winLine.contains(i), dot: i == engine.lastCell),
              ),
            ),
          ),
    ]);
  }

  // ---------------- Gomoku ----------------
  Widget _gomoku(double cw, Color Function(String) colorOf) {
    final b = engine.board;
    final n = engine.cols;
    return Stack(children: [
      Positioned.fill(child: CustomPaint(painter: _GomokuPainter(n))),
      for (int i = 0; i < n * n; i++)
        if (b[i] != null)
          Positioned(
            key: ValueKey('g$i'),
            left: (i % n) * cw,
            top: (i ~/ n) * cw,
            width: cw,
            height: cw,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .5, end: 1.0),
              duration: const Duration(milliseconds: 170),
              curve: Curves.easeOutBack,
              builder: (c, v, child) => Transform.scale(scale: v, child: child),
              child: Padding(
                padding: EdgeInsets.all(cw * .07),
                child: disc(colorOf(b[i]!), cw * .86,
                    ring: engine.winLine.contains(i), dot: i == engine.lastCell),
              ),
            ),
          ),
    ]);
  }
}

class _GridPainter extends CustomPainter {
  final int rows, cols;
  final Color bg, line;
  _GridPainter(this.rows, this.cols, this.bg, this.line);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = bg);
    final p = Paint()
      ..color = line
      ..strokeWidth = 1.3;
    final cw = s.width / cols;
    for (int i = 0; i <= cols; i++) {
      canvas.drawLine(Offset(i * cw, 0), Offset(i * cw, s.height), p);
    }
    for (int i = 0; i <= rows; i++) {
      canvas.drawLine(Offset(0, i * cw), Offset(s.width, i * cw), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _C4Painter extends CustomPainter {
  final int rows, cols;
  _C4Painter(this.rows, this.cols);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF1E4FD8));
    final cw = s.width / cols;
    final hole = Paint()..color = const Color(0xFF0B2370);
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        canvas.drawCircle(Offset((c + .5) * cw, (r + .5) * cw), cw * .4, hole);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _GomokuPainter extends CustomPainter {
  final int n;
  _GomokuPainter(this.n);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFD9B26F));
    final cw = s.width / n;
    final p = Paint()
      ..color = const Color(0xCC4A3418)
      ..strokeWidth = 1.1;
    for (int i = 0; i < n; i++) {
      final t = (i + .5) * cw;
      canvas.drawLine(Offset(.5 * cw, t), Offset(s.width - .5 * cw, t), p);
      canvas.drawLine(Offset(t, .5 * cw), Offset(t, s.height - .5 * cw), p);
    }
    final star = Paint()..color = const Color(0xFF4A3418);
    for (final r in const [3, 7, 11]) {
      for (final c in const [3, 7, 11]) {
        canvas.drawCircle(Offset((c + .5) * cw, (r + .5) * cw), cw * .11, star);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
