import 'dart:math';
import 'place_engines.dart';

class Move {
  final int from, to;
  final List<int> caps;
  final String? promo;
  final bool ep, castle;
  const Move(this.from, this.to,
      {this.caps = const [], this.promo, this.ep = false, this.castle = false});
  String encode() => '$from-$to';
}

abstract class GameEngine {
  List<String?> board = List.filled(64, null);
  bool whiteToMove = true;
  String? outcome; // white | black | draw
  int plies = 0;
  Move? last;

  List<Move> legalMoves();
  void apply(Move m);
  GameEngine clone();
  Move? aiMove(int level);
  bool get inCheck => false;

  List<Move> movesFrom(int sq) => legalMoves().where((m) => m.from == sq).toList();

  bool isWhitePiece(int sq) {
    final p = board[sq];
    return p != null && p[0].toLowerCase() == 'w';
  }

  Move? decode(String s) {
    final p = s.split('-');
    if (p.length != 2) return null;
    final f = int.tryParse(p[0]), t = int.tryParse(p[1]);
    for (final m in legalMoves()) {
      if (m.from == f && m.to == t) return m;
    }
    return null;
  }
}

GameEngine newEngine(String game) {
  switch (game) {
    case 'chess':
      return ChessEngine();
    case 'giveaway':
      return GiveawayEngine();
    case 'reversi':
      return ReversiEngine();
    case 'connect4':
      return Connect4Engine();
    case 'gomoku':
      return GomokuEngine();
    default:
      return CheckersEngine();
  }
}

// ======================= SHAXMAT =======================
const _vals = {'P': 100, 'N': 320, 'B': 330, 'R': 500, 'Q': 900, 'K': 0};
const _knight = [
  [-2, -1], [-2, 1], [-1, -2], [-1, 2], [1, -2], [1, 2], [2, -1], [2, 1]
];
const _diag = [[-1, -1], [-1, 1], [1, -1], [1, 1]];
const _orth = [[-1, 0], [1, 0], [0, -1], [0, 1]];

bool _in(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

class ChessEngine extends GameEngine {
  bool wK = true, wQ = true, bK = true, bQ = true;
  int ep = -1;
  int half = 0;

  ChessEngine() {
    const back = ['R', 'N', 'B', 'Q', 'K', 'B', 'N', 'R'];
    for (int c = 0; c < 8; c++) {
      board[c] = 'b${back[c]}';
      board[8 + c] = 'bP';
      board[48 + c] = 'wP';
      board[56 + c] = 'w${back[c]}';
    }
  }
  ChessEngine._copy();

  @override
  ChessEngine clone() {
    final e = ChessEngine._copy();
    e.board = List.of(board);
    e.whiteToMove = whiteToMove;
    e.outcome = outcome;
    e.plies = plies;
    e.last = last;
    e.wK = wK; e.wQ = wQ; e.bK = bK; e.bQ = bQ;
    e.ep = ep; e.half = half;
    return e;
  }

  int _king(bool white) => board.indexOf(white ? 'wK' : 'bK');

  @override
  bool get inCheck {
    final k = _king(whiteToMove);
    return k >= 0 && _attacked(k, !whiteToMove);
  }

  bool _attacked(int sq, bool byWhite) {
    final r = sq ~/ 8, c = sq % 8;
    final sP = byWhite ? 'wP' : 'bP';
    final sN = byWhite ? 'wN' : 'bN';
    final sK = byWhite ? 'wK' : 'bK';
    final sB = byWhite ? 'wB' : 'bB';
    final sR = byWhite ? 'wR' : 'bR';
    final sQ = byWhite ? 'wQ' : 'bQ';
    final pr = r + (byWhite ? 1 : -1);
    if (pr >= 0 && pr < 8) {
      if (c > 0 && board[pr * 8 + c - 1] == sP) return true;
      if (c < 7 && board[pr * 8 + c + 1] == sP) return true;
    }
    for (final d in _knight) {
      final rr = r + d[0], cc = c + d[1];
      if (_in(rr, cc) && board[rr * 8 + cc] == sN) return true;
    }
    for (final d in _diag) {
      final rr = r + d[0], cc = c + d[1];
      if (_in(rr, cc) && board[rr * 8 + cc] == sK) return true;
    }
    for (final d in _orth) {
      final rr = r + d[0], cc = c + d[1];
      if (_in(rr, cc) && board[rr * 8 + cc] == sK) return true;
    }
    for (final d in _diag) {
      int rr = r + d[0], cc = c + d[1];
      while (_in(rr, cc)) {
        final p = board[rr * 8 + cc];
        if (p != null) {
          if (p == sB || p == sQ) return true;
          break;
        }
        rr += d[0]; cc += d[1];
      }
    }
    for (final d in _orth) {
      int rr = r + d[0], cc = c + d[1];
      while (_in(rr, cc)) {
        final p = board[rr * 8 + cc];
        if (p != null) {
          if (p == sR || p == sQ) return true;
          break;
        }
        rr += d[0]; cc += d[1];
      }
    }
    return false;
  }

  void _pawn(List<Move> out, int s, int to, bool promo) {
    out.add(promo ? Move(s, to, promo: 'Q') : Move(s, to));
  }

  List<Move> _pseudo(bool white) {
    final out = <Move>[];
    final side = white ? 'w' : 'b';
    for (int s = 0; s < 64; s++) {
      final p = board[s];
      if (p == null || p[0] != side) continue;
      final r = s ~/ 8, c = s % 8;
      final t = p[1];
      if (t == 'P') {
        final dr = white ? -1 : 1;
        final startRow = white ? 6 : 1;
        final promoRow = white ? 0 : 7;
        final r1 = r + dr;
        if (r1 < 0 || r1 > 7) continue;
        if (board[r1 * 8 + c] == null) {
          _pawn(out, s, r1 * 8 + c, r1 == promoRow);
          if (r == startRow && board[(r + 2 * dr) * 8 + c] == null) {
            out.add(Move(s, (r + 2 * dr) * 8 + c));
          }
        }
        for (final dc in [-1, 1]) {
          final cc = c + dc;
          if (cc < 0 || cc > 7) continue;
          final to = r1 * 8 + cc;
          final tp = board[to];
          if (tp != null && tp[0] != side) {
            _pawn(out, s, to, r1 == promoRow);
          } else if (tp == null && to == ep) {
            out.add(Move(s, to, ep: true));
          }
        }
      } else if (t == 'N' || t == 'K') {
        final ds = t == 'N' ? _knight : [..._diag, ..._orth];
        for (final d in ds) {
          final rr = r + d[0], cc = c + d[1];
          if (!_in(rr, cc)) continue;
          final tp = board[rr * 8 + cc];
          if (tp == null || tp[0] != side) out.add(Move(s, rr * 8 + cc));
        }
      } else {
        final ds = t == 'B' ? _diag : t == 'R' ? _orth : [..._diag, ..._orth];
        for (final d in ds) {
          int rr = r + d[0], cc = c + d[1];
          while (_in(rr, cc)) {
            final tp = board[rr * 8 + cc];
            if (tp == null) {
              out.add(Move(s, rr * 8 + cc));
            } else {
              if (tp[0] != side) out.add(Move(s, rr * 8 + cc));
              break;
            }
            rr += d[0]; cc += d[1];
          }
        }
      }
    }
    return out;
  }

  @override
  List<Move> legalMoves() {
    final white = whiteToMove;
    final res = <Move>[];
    final king = _king(white);
    final kStr = white ? 'wK' : 'bK';
    for (final m in _pseudo(white)) {
      final from = m.from, to = m.to;
      final p = board[from], tp = board[to];
      int epSq = -1;
      String? epP;
      board[to] = p;
      board[from] = null;
      if (m.ep) {
        epSq = (from ~/ 8) * 8 + (to % 8);
        epP = board[epSq];
        board[epSq] = null;
      }
      final k = p == kStr ? to : king;
      final ok = k >= 0 && !_attacked(k, !white);
      board[from] = p;
      board[to] = tp;
      if (epSq >= 0) board[epSq] = epP;
      if (ok) res.add(m);
    }
    // rokirovka
    final ks = white ? 60 : 4;
    if (board[ks] == (white ? 'wK' : 'bK') && !_attacked(ks, !white)) {
      final canK = white ? wK : bK, canQ = white ? wQ : bQ;
      final rk = white ? 'wR' : 'bR';
      if (canK && board[ks + 1] == null && board[ks + 2] == null && board[ks + 3] == rk &&
          !_attacked(ks + 1, !white) && !_attacked(ks + 2, !white)) {
        res.add(Move(ks, ks + 2, castle: true));
      }
      if (canQ && board[ks - 1] == null && board[ks - 2] == null && board[ks - 3] == null &&
          board[ks - 4] == rk && !_attacked(ks - 1, !white) && !_attacked(ks - 2, !white)) {
        res.add(Move(ks, ks - 2, castle: true));
      }
    }
    return res;
  }

  void _raw(Move m) {
    final p = board[m.from]!;
    final white = p[0] == 'w';
    final target = board[m.to];
    board[m.to] = p;
    board[m.from] = null;
    if (m.ep) board[(m.from ~/ 8) * 8 + (m.to % 8)] = null;
    if (m.promo != null) board[m.to] = '${p[0]}${m.promo}';
    if (m.castle) {
      if (m.to == 62) { board[61] = board[63]; board[63] = null; }
      else if (m.to == 58) { board[59] = board[56]; board[56] = null; }
      else if (m.to == 6) { board[5] = board[7]; board[7] = null; }
      else if (m.to == 2) { board[3] = board[0]; board[0] = null; }
    }
    if (p == 'wK') { wK = false; wQ = false; }
    if (p == 'bK') { bK = false; bQ = false; }
    if (m.from == 63 || m.to == 63) wK = false;
    if (m.from == 56 || m.to == 56) wQ = false;
    if (m.from == 7 || m.to == 7) bK = false;
    if (m.from == 0 || m.to == 0) bQ = false;
    ep = -1;
    if (p[1] == 'P' && (m.to - m.from).abs() == 16) ep = (m.from + m.to) ~/ 2;
    half = (p[1] == 'P' || target != null || m.ep) ? 0 : half + 1;
    whiteToMove = !white;
    plies++;
    last = m;
  }

  @override
  void apply(Move m) {
    _raw(m);
    final moves = legalMoves();
    if (moves.isEmpty) {
      outcome = inCheck ? (whiteToMove ? 'black' : 'white') : 'draw';
    } else if (half >= 100 || _insufficient()) {
      outcome = 'draw';
    }
  }

  bool _insufficient() {
    int minors = 0;
    for (final p in board) {
      if (p == null) continue;
      final t = p[1];
      if (t == 'P' || t == 'R' || t == 'Q') return false;
      if (t == 'N' || t == 'B') minors++;
    }
    return minors <= 1;
  }

  int _eval() {
    int s = 0;
    for (int i = 0; i < 64; i++) {
      final p = board[i];
      if (p == null) continue;
      final white = p[0] == 'w';
      final r = i ~/ 8, c = i % 8;
      int v = _vals[p[1]]!;
      if (p[1] == 'P') {
        v += (white ? (6 - r) : (r - 1)) * 6;
        if (c >= 2 && c <= 5) v += 4;
      } else if (p[1] == 'N' || p[1] == 'B') {
        v += 14 - (((3.5 - r).abs() + (3.5 - c).abs()) * 3).round();
      }
      s += white ? v : -v;
    }
    return whiteToMove ? s : -s;
  }

  int _ord(Move m) {
    final t = board[m.to];
    int s = 0;
    if (t != null) s += 10 * _vals[t[1]]! - _vals[board[m.from]![1]]!;
    if (m.promo != null) s += 800;
    return s;
  }

  int _nega(int depth, int alpha, int beta) {
    if (depth == 0) return _eval();
    final moves = legalMoves();
    if (moves.isEmpty) return inCheck ? -100000 - depth : 0;
    moves.sort((a, b) => _ord(b) - _ord(a));
    for (final m in moves) {
      final e = clone().._raw(m);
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
    if (level == 0) {
      moves.sort((a, b) => _ord(b) - _ord(a));
      if (rnd.nextInt(100) < 35 && _ord(moves.first) > 0) return moves.first;
      return moves[rnd.nextInt(moves.length)];
    }
    final depth = level == 1 ? 2 : 3;
    Move? best;
    int bestScore = -1 << 30;
    moves.shuffle(rnd);
    moves.sort((a, b) => _ord(b) - _ord(a));
    for (final m in moves) {
      final e = clone().._raw(m);
      final sc = -e._nega(depth - 1, -1000000, 1000000) + rnd.nextInt(6);
      if (sc > bestScore) { bestScore = sc; best = m; }
    }
    return best;
  }
}

// ======================= SHASHKA =======================
class CheckersEngine extends GameEngine {
  int quiet = 0;

  CheckersEngine() {
    for (int r = 0; r < 8; r++) {
      for (int c = 0; c < 8; c++) {
        if ((r + c) % 2 == 0) continue;
        if (r < 3) board[r * 8 + c] = 'b';
        if (r > 4) board[r * 8 + c] = 'w';
      }
    }
  }
  CheckersEngine._copy();

  @override
  CheckersEngine clone() {
    final e = CheckersEngine._copy();
    e.board = List.of(board);
    e.whiteToMove = whiteToMove;
    e.outcome = outcome;
    e.plies = plies;
    e.last = last;
    e.quiet = quiet;
    return e;
  }

  void _dfs(int start, int sq, bool king, bool white, List<int> caps, List<Move> out) {
    bool any = false;
    final r = sq ~/ 8, c = sq % 8;
    for (final d in _diag) {
      final dr = d[0], dc = d[1];
      if (king) {
        int rr = r + dr, cc = c + dc;
        while (_in(rr, cc) && board[rr * 8 + cc] == null) { rr += dr; cc += dc; }
        if (!_in(rr, cc)) continue;
        final e = rr * 8 + cc;
        if (isWhitePiece(e) == white || caps.contains(e)) continue;
        int lr = rr + dr, lc = cc + dc;
        while (_in(lr, lc) && board[lr * 8 + lc] == null) {
          any = true;
          _dfs(start, lr * 8 + lc, true, white, [...caps, e], out);
          lr += dr; lc += dc;
        }
      } else {
        final er = r + dr, ec = c + dc, lr = r + 2 * dr, lc = c + 2 * dc;
        if (!_in(lr, lc)) continue;
        final e = er * 8 + ec;
        if (board[e] == null || isWhitePiece(e) == white || caps.contains(e)) continue;
        if (board[lr * 8 + lc] != null) continue;
        any = true;
        final promo = (white && lr == 0) || (!white && lr == 7);
        _dfs(start, lr * 8 + lc, promo, white, [...caps, e], out);
      }
    }
    if (!any && caps.isNotEmpty) out.add(Move(start, sq, caps: caps, promo: king ? 'K' : null));
  }

  @override
  List<Move> legalMoves() {
    final white = whiteToMove;
    final caps = <Move>[];
    final quietMoves = <Move>[];
    for (int s = 0; s < 64; s++) {
      final p = board[s];
      if (p == null || isWhitePiece(s) != white) continue;
      final king = p == p.toUpperCase();
      board[s] = null;
      _dfs(s, s, king, white, [], caps);
      board[s] = p;
    }
    if (caps.isNotEmpty) return caps;
    for (int s = 0; s < 64; s++) {
      final p = board[s];
      if (p == null || isWhitePiece(s) != white) continue;
      final king = p == p.toUpperCase();
      final r = s ~/ 8, c = s % 8;
      for (final d in _diag) {
        if (!king && d[0] != (white ? -1 : 1)) continue;
        int rr = r + d[0], cc = c + d[1];
        while (_in(rr, cc) && board[rr * 8 + cc] == null) {
          quietMoves.add(Move(s, rr * 8 + cc));
          if (!king) break;
          rr += d[0]; cc += d[1];
        }
      }
    }
    return quietMoves;
  }

  void _raw(Move m) {
    final p = board[m.from]!;
    final white = p.toLowerCase() == 'w';
    board[m.from] = null;
    for (final e in m.caps) { board[e] = null; }
    final tr = m.to ~/ 8;
    String np = p;
    if (p == 'w' && (tr == 0 || m.promo != null)) np = 'W';
    if (p == 'b' && (tr == 7 || m.promo != null)) np = 'B';
    board[m.to] = np;
    quiet = (m.caps.isNotEmpty || p == p.toLowerCase()) ? 0 : quiet + 1;
    whiteToMove = !white;
    plies++;
    last = m;
  }

  @override
  void apply(Move m) {
    final white = whiteToMove;
    _raw(m);
    final ms = legalMoves();
    if (ms.isEmpty) {
      outcome = white ? 'white' : 'black';
    } else if (quiet >= 30) {
      outcome = 'draw';
    }
  }

  int _eval() {
    int s = 0;
    for (int i = 0; i < 64; i++) {
      final p = board[i];
      if (p == null) continue;
      final white = p.toLowerCase() == 'w';
      final r = i ~/ 8;
      final king = p == p.toUpperCase();
      int v = king ? 320 : 100 + (white ? (7 - r) : r) * 4;
      s += white ? v : -v;
    }
    return whiteToMove ? s : -s;
  }

  int _nega(int depth, int alpha, int beta) {
    final moves = legalMoves();
    if (moves.isEmpty) return -100000 - depth;
    if (depth == 0) return _eval();
    for (final m in moves) {
      final e = clone().._raw(m);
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
    if (level == 0) {
      moves.shuffle(rnd);
      moves.sort((a, b) => b.caps.length - a.caps.length);
      if (rnd.nextInt(100) < 50) return moves.first;
      return moves[rnd.nextInt(moves.length)];
    }
    final depth = level == 1 ? 3 : 6;
    Move? best;
    int bestScore = -1 << 30;
    moves.shuffle(rnd);
    for (final m in moves) {
      final e = clone().._raw(m);
      final sc = -e._nega(depth - 1, -1000000, 1000000) + rnd.nextInt(4);
      if (sc > bestScore) { bestScore = sc; best = m; }
    }
    return best;
  }
}


// ======================= QARSHI SHASHKA =======================
// Qoidalari shashkadagi kabi, lekin g'alaba sharti teskari:
// barcha donalarini yo'qotgan yoki yura olmay qolgan tomon YUTADI.
class GiveawayEngine extends CheckersEngine {
  GiveawayEngine() : super();
  GiveawayEngine._copy() : super._copy();

  @override
  GiveawayEngine clone() {
    final e = GiveawayEngine._copy();
    e.board = List.of(board);
    e.whiteToMove = whiteToMove;
    e.outcome = outcome;
    e.plies = plies;
    e.last = last;
    e.quiet = quiet;
    return e;
  }

  @override
  void apply(Move m) {
    final white = whiteToMove;
    _raw(m);
    final ms = legalMoves();
    if (ms.isEmpty) {
      // navbat o'tgan tomonda yurish yo'q — shu tomon yutadi
      outcome = white ? 'black' : 'white';
    } else if (quiet >= 30) {
      outcome = 'draw';
    }
  }

  @override
  int _eval() => -super._eval();

  @override
  int _nega(int depth, int alpha, int beta) {
    final moves = legalMoves();
    if (moves.isEmpty) return 100000 + depth;
    if (depth == 0) return _eval();
    for (final m in moves) {
      final e = clone().._raw(m);
      final sc = -e._nega(depth - 1, -beta, -alpha);
      if (sc >= beta) return beta;
      if (sc > alpha) alpha = sc;
    }
    return alpha;
  }
}
