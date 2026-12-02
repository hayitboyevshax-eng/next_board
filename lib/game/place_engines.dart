import 'dart:math';
import 'engine.dart';

// Joylashtirish o'yinlari: Reversi, 4 qatorga, Gomoku.
// Yurish = Move(katak, katak). 4 qatorga'da — Move(ustun, ustun).
// Birinchi yuruvchi dona 'w', ikkinchisi 'b' deb belgilanadi (ichki kodda oq/qora).

const _d8 = [
  [-1, -1], [-1, 0], [-1, 1], [0, -1], [0, 1], [1, -1], [1, 0], [1, 1]
];
const _d4 = [
  [0, 1], [1, 0], [1, 1], [1, -1]
];

abstract class PlaceEngine extends GameEngine {
  int get rows;
  int get cols;
  int lastCell = -1;
  List<int> winLine = const [];
  String? info; // 'pass' — oldingi yurishdan keyin raqibda yurish yo'q edi

  void initBoard() {
    board = List<String?>.filled(rows * cols, null);
  }

  void copyTo(PlaceEngine e) {
    e.board = List<String?>.of(board);
    e.whiteToMove = whiteToMove;
    e.outcome = outcome;
    e.plies = plies;
    e.last = last;
    e.lastCell = lastCell;
    e.winLine = winLine;
    e.info = info;
  }

  bool inb(int r, int c) => r >= 0 && r < rows && c >= 0 && c < cols;

  /// [cell] orqali o'tuvchi, kamida [need] ta [me] donadan iborat qatorni qaytaradi.
  List<int>? lineThrough(int cell, String me, int need) {
    final r0 = cell ~/ cols, c0 = cell % cols;
    for (final d in _d4) {
      final line = <int>[cell];
      for (final s in const [1, -1]) {
        int r = r0 + d[0] * s, c = c0 + d[1] * s;
        while (inb(r, c) && board[r * cols + c] == me) {
          line.add(r * cols + c);
          r += d[0] * s;
          c += d[1] * s;
        }
      }
      if (line.length >= need) return line;
    }
    return null;
  }
}

// ======================= REVERSI =======================
const _rw = [
  100, -20, 10, 5, 5, 10, -20, 100,
  -20, -50, -2, -2, -2, -2, -50, -20,
  10, -2, -1, -1, -1, -1, -2, 10,
  5, -2, -1, -1, -1, -1, -2, 5,
  5, -2, -1, -1, -1, -1, -2, 5,
  10, -2, -1, -1, -1, -1, -2, 10,
  -20, -50, -2, -2, -2, -2, -50, -20,
  100, -20, 10, 5, 5, 10, -20, 100,
];

class ReversiEngine extends PlaceEngine {
  @override
  int get rows => 8;
  @override
  int get cols => 8;

  ReversiEngine() {
    initBoard();
    board[27] = 'w';
    board[36] = 'w';
    board[28] = 'b';
    board[35] = 'b';
  }
  ReversiEngine._copy();

  @override
  ReversiEngine clone() {
    final e = ReversiEngine._copy();
    copyTo(e);
    return e;
  }

  List<int> _flips(int sq, bool white) {
    if (board[sq] != null) return const [];
    final me = white ? 'w' : 'b';
    final r0 = sq ~/ 8, c0 = sq % 8;
    final out = <int>[];
    for (final d in _d8) {
      int r = r0 + d[0], c = c0 + d[1];
      final line = <int>[];
      while (r >= 0 && r < 8 && c >= 0 && c < 8) {
        final p = board[r * 8 + c];
        if (p == null) break;
        if (p == me) {
          out.addAll(line);
          break;
        }
        line.add(r * 8 + c);
        r += d[0];
        c += d[1];
      }
    }
    return out;
  }

  bool _has(bool white) {
    for (int i = 0; i < 64; i++) {
      if (_flips(i, white).isNotEmpty) return true;
    }
    return false;
  }

  int _mob(bool white) {
    int n = 0;
    for (int i = 0; i < 64; i++) {
      if (_flips(i, white).isNotEmpty) n++;
    }
    return n;
  }

  @override
  List<Move> legalMoves() {
    final out = <Move>[];
    for (int i = 0; i < 64; i++) {
      final f = _flips(i, whiteToMove);
      if (f.isNotEmpty) out.add(Move(i, i, caps: f));
    }
    return out;
  }

  @override
  void apply(Move m) {
    info = null;
    final me = whiteToMove ? 'w' : 'b';
    board[m.to] = me;
    for (final f in m.caps) {
      board[f] = me;
    }
    last = m;
    lastCell = m.to;
    plies++;
    whiteToMove = !whiteToMove;
    if (_has(whiteToMove)) return;
    if (_has(!whiteToMove)) {
      whiteToMove = !whiteToMove; // raqibda yurish yo'q — navbat yana yuruvchida
      info = 'pass';
      return;
    }
    int w = 0, b = 0;
    for (final p in board) {
      if (p == 'w') w++;
      if (p == 'b') b++;
    }
    outcome = w > b ? 'white' : (b > w ? 'black' : 'draw');
  }

  int _final() {
    int w = 0, b = 0;
    for (final p in board) {
      if (p == 'w') w++;
      if (p == 'b') b++;
    }
    final d = (w - b) * 1000;
    return whiteToMove ? d : -d;
  }

  int _eval() {
    int s = 0;
    for (int i = 0; i < 64; i++) {
      final p = board[i];
      if (p == 'w') s += _rw[i];
      if (p == 'b') s -= _rw[i];
    }
    s += (_mob(true) - _mob(false)) * 6;
    return whiteToMove ? s : -s;
  }

  int _nega(int depth, int alpha, int beta) {
    if (outcome != null) return _final();
    if (depth == 0) return _eval();
    for (final m in legalMoves()) {
      final e = clone()..apply(m);
      final same = e.whiteToMove == whiteToMove;
      final sc = same ? e._nega(depth - 1, alpha, beta) : -e._nega(depth - 1, -beta, -alpha);
      if (sc >= beta) return beta;
      if (sc > alpha) alpha = sc;
    }
    return alpha;
  }

  @override
  Move? aiMove(int level) {
    final moves = legalMoves();
    if (moves.isEmpty) return null;
    final rnd = Random();
    if (level == 0) {
      moves.shuffle(rnd);
      if (rnd.nextInt(100) < 50) {
        moves.sort((a, b) => b.caps.length - a.caps.length);
      }
      return moves.first;
    }
    final depth = level == 1 ? 3 : 5;
    Move? best;
    int bestScore = -1 << 30;
    moves.shuffle(rnd);
    for (final m in moves) {
      final e = clone()..apply(m);
      final same = e.whiteToMove == whiteToMove;
      final sc = (same ? e._nega(depth - 1, -1000000, 1000000) : -e._nega(depth - 1, -1000000, 1000000)) +
          rnd.nextInt(3);
      if (sc > bestScore) {
        bestScore = sc;
        best = m;
      }
    }
    return best;
  }
}

// ======================= 4 QATORGA =======================
class Connect4Engine extends PlaceEngine {
  @override
  int get rows => 6;
  @override
  int get cols => 7;

  Connect4Engine() {
    initBoard();
  }
  Connect4Engine._copy();

  @override
  Connect4Engine clone() {
    final e = Connect4Engine._copy();
    copyTo(e);
    return e;
  }

  @override
  List<Move> legalMoves() => [
        for (int c = 0; c < 7; c++)
          if (board[c] == null) Move(c, c)
      ];

  @override
  void apply(Move m) {
    info = null;
    int r = 5;
    while (r >= 0 && board[r * 7 + m.to] != null) {
      r--;
    }
    if (r < 0) return;
    final me = whiteToMove ? 'w' : 'b';
    final cell = r * 7 + m.to;
    board[cell] = me;
    lastCell = cell;
    last = m;
    plies++;
    final line = lineThrough(cell, me, 4);
    if (line != null) {
      winLine = line;
      outcome = whiteToMove ? 'white' : 'black';
    } else if (plies >= 42) {
      outcome = 'draw';
    }
    whiteToMove = !whiteToMove;
  }

  int _eval() {
    final me = whiteToMove ? 'w' : 'b';
    int s = 0;
    for (int r = 0; r < 6; r++) {
      if (board[r * 7 + 3] == me) s += 3;
      if (board[r * 7 + 3] != null && board[r * 7 + 3] != me) s -= 3;
    }
    for (int r = 0; r < 6; r++) {
      for (int c = 0; c < 7; c++) {
        for (final d in _d4) {
          final r1 = r + 3 * d[0], c1 = c + 3 * d[1];
          if (r1 < 0 || r1 >= 6 || c1 < 0 || c1 >= 7) continue;
          int mine = 0, theirs = 0;
          for (int k = 0; k < 4; k++) {
            final p = board[(r + k * d[0]) * 7 + c + k * d[1]];
            if (p == null) continue;
            if (p == me) { mine++; } else { theirs++; }
          }
          if (mine > 0 && theirs > 0) continue;
          if (mine == 3) s += 6;
          if (mine == 2) s += 2;
          if (theirs == 3) s -= 5;
          if (theirs == 2) s -= 2;
        }
      }
    }
    return s;
  }

  static const _order = [3, 2, 4, 1, 5, 0, 6];

  int _nega(int depth, int alpha, int beta) {
    if (outcome != null) return outcome == 'draw' ? 0 : -(1000 + depth);
    if (depth == 0) return _eval();
    for (final c in _order) {
      if (board[c] != null) continue;
      final e = clone()..apply(Move(c, c));
      final sc = -e._nega(depth - 1, -beta, -alpha);
      if (sc >= beta) return beta;
      if (sc > alpha) alpha = sc;
    }
    return alpha;
  }

  @override
  Move? aiMove(int level) {
    final moves = legalMoves();
    if (moves.isEmpty) return null;
    final rnd = Random();
    final mine = whiteToMove ? 'white' : 'black';
    // darrov g'alaba
    for (final m in moves) {
      if ((clone()..apply(m)).outcome == mine) return m;
    }
    if (level == 0) {
      if (rnd.nextInt(100) < 60) {
        for (final m in moves) {
          final e = clone();
          e.whiteToMove = !whiteToMove;
          e.apply(m);
          if (e.outcome != null && e.outcome != 'draw') return m; // raqib g'alabasini to'sish
        }
      }
      return moves[rnd.nextInt(moves.length)];
    }
    final depth = level == 1 ? 4 : 7;
    Move? best;
    int bestScore = -1 << 30;
    for (final c in _order) {
      if (board[c] != null) continue;
      final e = clone()..apply(Move(c, c));
      final sc = -e._nega(depth - 1, -1000000, 1000000) + (level == 1 ? rnd.nextInt(3) : 0);
      if (sc > bestScore) {
        bestScore = sc;
        best = Move(c, c);
      }
    }
    return best;
  }
}

// ======================= GOMOKU =======================
class GomokuEngine extends PlaceEngine {
  static const n = 15;
  @override
  int get rows => n;
  @override
  int get cols => n;

  GomokuEngine() {
    initBoard();
  }
  GomokuEngine._copy();

  @override
  GomokuEngine clone() {
    final e = GomokuEngine._copy();
    copyTo(e);
    return e;
  }

  @override
  List<Move> legalMoves() => [
        for (int i = 0; i < n * n; i++)
          if (board[i] == null) Move(i, i)
      ];

  @override
  void apply(Move m) {
    info = null;
    if (board[m.to] != null) return;
    final me = whiteToMove ? 'w' : 'b';
    board[m.to] = me;
    lastCell = m.to;
    last = m;
    plies++;
    final line = lineThrough(m.to, me, 5);
    if (line != null) {
      winLine = line;
      outcome = whiteToMove ? 'white' : 'black';
    } else if (plies >= n * n) {
      outcome = 'draw';
    }
    whiteToMove = !whiteToMove;
  }

  // ---- AI ----
  static int _pat(int cnt, int open) {
    if (cnt >= 5) return 100000;
    if (open == 0) return 0;
    switch (cnt) {
      case 4:
        return open == 2 ? 10000 : 1000;
      case 3:
        return open == 2 ? 1000 : 100;
      case 2:
        return open == 2 ? 100 : 10;
      default:
        return open == 2 ? 10 : 1;
    }
  }

  /// [me] donasi [cell] ga qo'yilsa, hosil bo'ladigan qatorlar bahosi.
  int _score(int cell, String me) {
    final r0 = cell ~/ n, c0 = cell % n;
    int total = 0;
    for (final d in _d4) {
      int cnt = 1, open = 0;
      for (final s in const [1, -1]) {
        int r = r0 + d[0] * s, c = c0 + d[1] * s;
        while (r >= 0 && r < n && c >= 0 && c < n && board[r * n + c] == me) {
          cnt++;
          r += d[0] * s;
          c += d[1] * s;
        }
        if (r >= 0 && r < n && c >= 0 && c < n && board[r * n + c] == null) open++;
      }
      total += _pat(cnt, open);
    }
    return total;
  }

  List<int> _cands() {
    final out = <int>[];
    final seen = List<bool>.filled(n * n, false);
    bool any = false;
    for (int i = 0; i < n * n; i++) {
      if (board[i] == null) continue;
      any = true;
      final r = i ~/ n, c = i % n;
      for (int dr = -2; dr <= 2; dr++) {
        for (int dc = -2; dc <= 2; dc++) {
          final rr = r + dr, cc = c + dc;
          if (rr < 0 || rr >= n || cc < 0 || cc >= n) continue;
          final k = rr * n + cc;
          if (board[k] == null && !seen[k]) {
            seen[k] = true;
            out.add(k);
          }
        }
      }
    }
    if (!any) out.add((n ~/ 2) * n + n ~/ 2);
    return out;
  }

  int _bestFor(String who) {
    int best = 0;
    for (final c in _cands()) {
      final s = _score(c, who);
      if (s > best) best = s;
    }
    return best;
  }

  @override
  Move? aiMove(int level) {
    final cands = _cands();
    if (cands.isEmpty) return null;
    final me = whiteToMove ? 'w' : 'b', op = whiteToMove ? 'b' : 'w';
    final rnd = Random();
    final own = <int, int>{}, opp = <int, int>{};
    int? win, block;
    for (final c in cands) {
      own[c] = _score(c, me);
      opp[c] = _score(c, op);
      if (own[c]! >= 100000) win ??= c;
      if (opp[c]! >= 100000) block ??= c;
    }
    if (level == 0) {
      if (win != null && rnd.nextInt(100) < 70) return Move(win, win);
      if (block != null && rnd.nextInt(100) < 50) return Move(block, block);
      final k = cands[rnd.nextInt(cands.length)];
      return Move(k, k);
    }
    if (win != null) return Move(win, win);
    if (block != null) return Move(block, block);

    double sc(int c) {
      final r = c ~/ n, col = c % n;
      final center = 7 - max((r - 7).abs(), (col - 7).abs());
      return own[c]! * 1.05 + opp[c]! * 0.9 + center * 0.5;
    }

    final order = List<int>.of(cands)..sort((a, b) => sc(b).compareTo(sc(a)));
    if (level == 1) {
      if (order.length > 2 && rnd.nextInt(100) < 25) {
        final k = order[1 + rnd.nextInt(2)];
        return Move(k, k);
      }
      return Move(order.first, order.first);
    }
    // qiyin: eng yaxshi 8 nomzod uchun raqibning javobini ham hisobga olamiz
    int pick = order.first;
    double bestV = -1e18;
    for (final t in order.take(8)) {
      final e = clone()..apply(Move(t, t));
      final v = own[t]! * 1.05 + opp[t]! * 0.5 - e._bestFor(op) * 0.9;
      if (v > bestV) {
        bestV = v;
        pick = t;
      }
    }
    return Move(pick, pick);
  }
}
