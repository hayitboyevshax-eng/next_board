import 'dart:math' as math;

/// Billiard (yengil versiya, 9 shar): fizika, qoidalar va oddiy kompyuter o'yinchisi.
/// Barcha koordinatalar o'yin yuzasiga nisbatan (0..w, 0..h).

class BallState {
  final int n; // 0 = oq shar, 1..9
  double x, y, vx = 0, vy = 0;
  // Sirt aylanishi: (wx,wy) — sharning "dumalash tezligi" (omega*R). Toza dumalashda w == v.
  // v - w farqi sirpanish; ishqalanish uni yo'qotadi (shu tufayli «follow» va «draw» zarbalari ishlaydi).
  double wx = 0, wy = 0;
  // Yon aylanish (english), px/s. Musbat — soat strelkasi bo'yicha (ekranda).
  double ws = 0;
  bool potted = false;

  // Faqat ko'rinish uchun: sharning aylanishi (fizikaga ta'sir qilmaydi).
  // (sx,sy,sz) — raqam dog'i yo'nalishi, (kx,ky,kz) — 9-shar yo'lining o'qi (birlik vektorlar).
  double sx = 0, sy = 0, sz = 1;
  double kx = 0, ky = 1, kz = 0;

  BallState(this.n, this.x, this.y);
  bool get moving => vx != 0 || vy != 0 || wx != 0 || wy != 0;
  double get speed => math.sqrt(vx * vx + vy * vy);

  /// Shar (dx,dy) siljiganda sirpanmasdan dumalaydi: o'q = (-dy, dx, 0), burchak = theta.
  void roll(double dx, double dy, double theta) {
    final l = math.sqrt(dx * dx + dy * dy);
    if (l < 1e-9 || theta == 0) return;
    final ax = -dy / l, ay = dx / l;
    final c = math.cos(theta), s = math.sin(theta);
    // Rodrigues: v' = v*c + (a x v)*s + a*(a.v)*(1-c),  a = (ax, ay, 0)
    var d = ax * sx + ay * sy;
    final nsx = sx * c + (ay * sz) * s + ax * d * (1 - c);
    final nsy = sy * c + (-ax * sz) * s + ay * d * (1 - c);
    final nsz = sz * c + (ax * sy - ay * sx) * s;
    sx = nsx;
    sy = nsy;
    sz = nsz;
    d = ax * kx + ay * ky;
    final nkx = kx * c + (ay * kz) * s + ax * d * (1 - c);
    final nky = ky * c + (-ax * kz) * s + ay * d * (1 - c);
    final nkz = kz * c + (ax * ky - ay * kx) * s;
    kx = nkx;
    ky = nky;
    kz = nkz;
  }

  /// Boshlang'ich holatni tasodifiy aylantiradi (raqamlar hammasi bir xil turmasin)
  void scramble(math.Random rnd) {
    final a = rnd.nextDouble() * math.pi * 2;
    roll(math.cos(a), math.sin(a), rnd.nextDouble() * math.pi * 1.4);
  }
}

class Pocket {
  final double x, y, r;
  const Pocket(this.x, this.y, this.r);
}

class AimInfo {
  final double dist; // oq shar markazi bosib o'tadigan masofa
  final BallState? hit; // birinchi uriladigan shar (bo'lsa)
  const AimInfo(this.dist, this.hit);
}

class ShotPlan {
  final double angle, speed, score;
  const ShotPlan(this.angle, this.speed, this.score);
}

class ShotResult {
  final String? foul;
  final bool win;
  final List<int> potted;
  const ShotResult(this.foul, this.win, this.potted);
  bool get continues => foul == null && potted.isNotEmpty;
}

class BilliardEngine {
  static const double w = 1200, h = 600, r = 17;
  static const double footX = w * 0.75, headX = w * 0.25, midY = h / 2;
  static const pockets = <Pocket>[
    Pocket(0, 0, 40),
    Pocket(w / 2, 0, 36),
    Pocket(w, 0, 40),
    Pocket(0, h, 40),
    Pocket(w / 2, h, 36),
    Pocket(w, h, 40),
  ];

  static const double _decel = 55, _drag = 0.75, _restBall = 0.96, _stop = 7;
  static const double _muS = 1100; // sirpanish ishqalanishi (px/s^2)
  static const double _muCushion = 0.14, _muBall = 0.05;
  static const double _pivot = 150; // yon aylanishning sekin so'nishi (px/s^2)

  final List<BallState> balls = [];
  late BallState cue;
  int shots = 0;
  int? firstHit;
  int _lowestBefore = 1;
  bool cuePotted = false;
  final List<int> pottedNow = [];

  void Function(double strength)? onHit;
  void Function()? onPot;
  /// Shar cho'ntakka tushganda: shar raqami, cho'ntak markazi va shar oxirgi o'rni (animatsiya uchun)
  void Function(int n, double px, double py, double bx, double by)? onPotAt;
  void Function(double strength)? onCushion;

  BilliardEngine() {
    reset();
  }

  void reset([math.Random? rnd]) {
    rnd ??= math.Random();
    balls.clear();
    cue = BallState(0, headX, midY)..scramble(rnd);
    balls.add(cue);
    final others = <int>[2, 3, 4, 5, 6, 7, 8]..shuffle(rnd);
    const counts = [1, 2, 3, 2, 1];
    const dx = 2 * r * 0.8660254 + 0.6;
    int k = 0;
    for (int i = 0; i < 5; i++) {
      for (int j = 0; j < counts[i]; j++) {
        int n;
        if (i == 0) {
          n = 1;
        } else if (i == 2 && j == 1) {
          n = 9;
        } else {
          n = others[k++];
        }
        balls.add(BallState(n, footX + i * dx, midY + (j - (counts[i] - 1) / 2) * (2 * r + 0.6))..scramble(rnd));
      }
    }
    shots = 0;
    firstHit = null;
    cuePotted = false;
    pottedNow.clear();
  }

  // ---------------------------------------------------------------- yordamchilar

  BallState? ball(int n) {
    for (final b in balls) {
      if (b.n == n) return b;
    }
    return null;
  }

  Iterable<BallState> get objects => balls.where((b) => b.n != 0 && !b.potted);

  int get lowest {
    int m = 99;
    for (final b in objects) {
      if (b.n < m) m = b.n;
    }
    return m;
  }

  bool get anyMoving => balls.any((b) => !b.potted && b.moving);
  bool get isRack => shots == 0;

  // ---------------------------------------------------------------- zarba

  /// [spinV] -1..1: pastga (draw) .. tepaga (follow); [spinS] -1..1: chapga .. o'ngga (english).
  void shoot(double angle, double speed, {double spinV = 0, double spinS = 0}) {
    firstHit = null;
    cuePotted = false;
    pottedNow.clear();
    _lowestBefore = lowest;
    final dx = math.cos(angle), dy = math.sin(angle);
    cue.vx = dx * speed;
    cue.vy = dy * speed;
    final sv = spinV.clamp(-1.0, 1.0).toDouble();
    final k = sv >= 0 ? 0.15 + 1.65 * sv : 0.15 + 1.35 * sv; // 0.15 ≈ «stun», 1.0 = toza dumalash
    cue.wx = dx * speed * k;
    cue.wy = dy * speed * k;
    cue.ws = -spinS.clamp(-1.0, 1.0).toDouble() * 0.42 * speed;
    shots++;
  }

  void _pot(BallState b, Pocket pk) {
    final bx = b.x, by = b.y;
    b.potted = true;
    b.vx = 0;
    b.vy = 0;
    b.wx = 0;
    b.wy = 0;
    b.ws = 0;
    if (b.n == 0) {
      cuePotted = true;
    } else {
      pottedNow.add(b.n);
    }
    onPot?.call();
    onPotAt?.call(b.n, pk.x, pk.y, bx, by);
  }

  /// Bitta shar uchun sirpanish / dumalash ishqalanishi (dt soniya)
  void _friction(BallState b, double dt) {
    final sx = b.vx - b.wx, sy = b.vy - b.wy;
    final sl = math.sqrt(sx * sx + sy * sy);
    if (sl > 4) {
      // sirpanish: v kamayadi, w oshadi (qattiq shar uchun w 2.5 marta tez)
      double f = _muS * dt;
      if (3.5 * f > sl) f = sl / 3.5;
      final ux = sx / sl, uy = sy / sl;
      b.vx -= f * ux;
      b.vy -= f * uy;
      b.wx += 2.5 * f * ux;
      b.wy += 2.5 * f * uy;
    } else {
      // toza dumalash
      b.wx = b.vx;
      b.wy = b.vy;
      final sp = math.sqrt(b.vx * b.vx + b.vy * b.vy);
      final ns = sp - (_decel + _drag * sp) * dt;
      if (ns <= _stop) {
        b.vx = 0;
        b.vy = 0;
        b.wx = 0;
        b.wy = 0;
      } else {
        final k = ns / sp;
        b.vx *= k;
        b.vy *= k;
        b.wx = b.vx;
        b.wy = b.vy;
      }
    }
    // yon aylanish sekin so'nadi
    if (b.ws != 0) {
      final d = _pivot * dt;
      b.ws = b.ws.abs() <= d ? 0 : b.ws - d * (b.ws > 0 ? 1 : -1);
    }
  }

  /// Bort bilan to'qnashuv (n — stol tashqarisiga qarab normal). Tezlik bortga qarab kelsa ishlaydi.
  void _cushion(BallState b, double nx, double ny) {
    final tx = -ny, ty = nx;
    final vn = b.vx * nx + b.vy * ny;
    if (vn <= 0) return;
    final vt = b.vx * tx + b.vy * ty;
    final e = math.max(0.58, 0.86 - vn / 8000); // tez urilsa rezina ko'proq yutadi
    final newVn = -vn * e;
    var nvt = vt;
    final slip = vt + b.ws; // bort bilan tegish nuqtasining sirpanishi (yon aylanish ham kiradi)
    if (slip.abs() > 1e-6) {
      final f = math.min(_muCushion * (1 + e) * vn, slip.abs() / 3.5) * (slip > 0 ? 1 : -1);
      nvt -= f;
      b.ws -= 2.5 * f;
    }
    final wt = b.wx * tx + b.wy * ty;
    b.vx = newVn * nx + nvt * tx;
    b.vy = newVn * ny + nvt * ty;
    b.wx = newVn * nx + wt * tx; // bortga tik tashkil etuvchi toza dumalaydi, yon tashkil etuvchi saqlanadi
    b.wy = newVn * ny + wt * ty;
    onCushion?.call(vn);
  }

  /// Fizikaning bitta kichik qadami (dt soniya)
  void step(double dt) {
    for (final b in balls) {
      if (b.potted || !b.moving) continue;
      final ws2 = math.sqrt(b.wx * b.wx + b.wy * b.wy);
      b.roll(b.wx * dt, b.wy * dt, ws2 * dt / r);
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      _friction(b, dt);
    }

    // cho'ntaklar va bortlar
    for (final b in balls) {
      if (b.potted) continue;
      bool inPocket = false;
      for (final p in pockets) {
        final dx = b.x - p.x, dy = b.y - p.y;
        if (dx * dx + dy * dy < p.r * p.r) {
          _pot(b, p);
          inPocket = true;
          break;
        }
      }
      if (inPocket) continue;
      if (b.x < r) {
        b.x = r;
        _cushion(b, -1, 0);
      } else if (b.x > w - r) {
        b.x = w - r;
        _cushion(b, 1, 0);
      }
      if (b.y < r) {
        b.y = r;
        _cushion(b, 0, -1);
      } else if (b.y > h - r) {
        b.y = h - r;
        _cushion(b, 0, 1);
      }
    }

    // sharlar to'qnashuvi (massalari teng)
    const minD = 2 * r;
    for (int i = 0; i < balls.length; i++) {
      final a = balls[i];
      if (a.potted) continue;
      for (int j = i + 1; j < balls.length; j++) {
        final b = balls[j];
        if (b.potted) continue;
        if (!a.moving && !b.moving) continue;
        final dx = b.x - a.x, dy = b.y - a.y;
        final d2 = dx * dx + dy * dy;
        if (d2 >= minD * minD) continue;
        final d = math.sqrt(d2);
        double nx = 1, ny = 0;
        if (d > 1e-6) {
          nx = dx / d;
          ny = dy / d;
        }
        final overlap = minD - d;
        a.x -= nx * overlap / 2;
        a.y -= ny * overlap / 2;
        b.x += nx * overlap / 2;
        b.y += ny * overlap / 2;
        final rv = (a.vx - b.vx) * nx + (a.vy - b.vy) * ny;
        if (rv <= 0) continue; // allaqachon uzoqlashmoqda
        final aRest = a.speed < 20, bRest = b.speed < 20;
        final imp = rv * (1 + _restBall) / 2;
        // ishqalanish ("throw"): tegish nuqtasidagi sirpanish
        final tx = -ny, ty = nx;
        final ut = (a.vx - b.vx) * tx + (a.vy - b.vy) * ty + a.ws + b.ws;
        double ft = 0;
        if (ut.abs() > 1e-6) {
          ft = math.min(_muBall * imp, ut.abs() / 7) * (ut > 0 ? 1 : -1);
        }
        a.vx -= imp * nx + ft * tx;
        a.vy -= imp * ny + ft * ty;
        b.vx += imp * nx - ft * tx;
        b.vy += imp * ny - ft * ty;
        a.ws -= 2.5 * ft;
        b.ws -= 2.5 * ft;
        // turgan shar urilganda deyarli dumalab ketadi (qisqa sirpanish)
        if (aRest) {
          a.wx = a.vx * 0.6;
          a.wy = a.vy * 0.6;
        }
        if (bRest) {
          b.wx = b.vx * 0.6;
          b.wy = b.vy * 0.6;
        }
        if (firstHit == null && (a.n == 0 || b.n == 0)) {
          firstHit = a.n == 0 ? b.n : a.n;
        }
        onHit?.call(rv);
      }
    }
  }

  // ---------------------------------------------------------------- qoidalar

  /// Barcha sharlar to'xtagach chaqiriladi.
  ShotResult resolve() {
    String? foul;
    if (cuePotted) {
      foul = 'Oq shar cho‘ntakka tushdi';
    } else if (firstHit == null) {
      foul = 'Hech qaysi shar urilmadi';
    } else if (firstHit != _lowestBefore) {
      foul = 'Avval $_lowestBefore-sharga urish kerak edi';
    }
    final potted = List<int>.from(pottedNow);
    bool win = false;
    if (potted.contains(9)) {
      if (foul == null) {
        win = true;
      } else {
        _respot9();
      }
    }
    return ShotResult(foul, win, potted);
  }

  void _respot9() {
    final b = ball(9);
    if (b == null) return;
    b.potted = false;
    b.vx = 0;
    b.vy = 0;
    b.wx = 0;
    b.wy = 0;
    b.ws = 0;
    for (double dx = 0; dx < 600; dx += 4) {
      for (final sx in [footX + dx, footX - dx]) {
        if (canPlace(sx, midY, b)) {
          b.x = sx;
          b.y = midY;
          return;
        }
      }
    }
    b.x = footX;
    b.y = midY;
  }

  bool canPlace(double x, double y, BallState skip) {
    if (x < r || x > w - r || y < r || y > h - r) return false;
    for (final p in pockets) {
      final dx = x - p.x, dy = y - p.y;
      final lim = p.r + r * 0.5;
      if (dx * dx + dy * dy < lim * lim) return false;
    }
    for (final b in balls) {
      if (b.potted || identical(b, skip)) continue;
      final dx = b.x - x, dy = b.y - y;
      if (dx * dx + dy * dy < (2 * r + 1) * (2 * r + 1)) return false;
    }
    return true;
  }

  void placeCueDefault() {
    cue.potted = false;
    cue.vx = 0;
    cue.vy = 0;
    cue.wx = 0;
    cue.wy = 0;
    cue.ws = 0;
    for (double dx = 0; dx < 400; dx += 6) {
      for (final sx in [headX - dx, headX + dx]) {
        if (canPlace(sx, midY, cue)) {
          cue.x = sx;
          cue.y = midY;
          return;
        }
      }
    }
    cue.x = headX;
    cue.y = midY;
  }

  /// Xatodan keyin: oq shar tushib ketgan bo'lsa, stolga qaytariladi
  void prepareBallInHand() {
    if (cuePotted || cue.potted) placeCueDefault();
  }

  // ---------------------------------------------------------------- mo'ljal

  /// Berilgan burchak bo'yicha oq shar qayergacha yuradi va birinchi nimaga uradi
  AimInfo rayCast(double angle) {
    final dx = math.cos(angle), dy = math.sin(angle);
    double t = 1e9;
    if (dx > 1e-9) {
      t = math.min(t, (w - r - cue.x) / dx);
    } else if (dx < -1e-9) {
      t = math.min(t, (r - cue.x) / dx);
    }
    if (dy > 1e-9) {
      t = math.min(t, (h - r - cue.y) / dy);
    } else if (dy < -1e-9) {
      t = math.min(t, (r - cue.y) / dy);
    }
    BallState? hit;
    for (final b in objects) {
      final fx = cue.x - b.x, fy = cue.y - b.y;
      final bb = fx * dx + fy * dy;
      final cc = fx * fx + fy * fy - 4 * r * r;
      final disc = bb * bb - cc;
      if (disc < 0) continue;
      final t1 = -bb - math.sqrt(disc);
      if (t1 >= 0 && t1 < t) {
        t = t1;
        hit = b;
      }
    }
    return AimInfo(math.max(0.0, t), hit);
  }

  // ---------------------------------------------------------------- kompyuter

  bool _clear(double x1, double y1, double x2, double y2, double minDist, BallState a, BallState b) {
    final sx = x2 - x1, sy = y2 - y1;
    final len2 = sx * sx + sy * sy;
    for (final o in balls) {
      if (o.potted || identical(o, a) || identical(o, b)) continue;
      double t = len2 == 0 ? 0.0 : ((o.x - x1) * sx + (o.y - y1) * sy) / len2;
      t = math.max(0.0, math.min(1.0, t));
      final px = x1 + sx * t - o.x, py = y1 + sy * t - o.y;
      if (px * px + py * py < minDist * minDist) return false;
    }
    return true;
  }

  /// Eng yaxshi zarbani topadi (eng kichik raqamli sharga qarab)
  ShotPlan planShot(math.Random rnd, {double noise = 0.03}) {
    final t = ball(lowest);
    if (t == null) return const ShotPlan(0, 900, -1000);
    if (isRack) {
      final a = math.atan2(t.y - cue.y, t.x - cue.x);
      return ShotPlan(a + (rnd.nextDouble() - .5) * noise, 2200, 0);
    }
    ShotPlan? best;
    for (final p in pockets) {
      var ux = p.x - t.x, uy = p.y - t.y;
      final d = math.sqrt(ux * ux + uy * uy);
      if (d < 1) continue;
      ux /= d;
      uy /= d;
      final gx = t.x - ux * 2 * r, gy = t.y - uy * 2 * r;
      if (gx < r || gx > w - r || gy < r || gy > h - r) continue;
      final cx = gx - cue.x, cy = gy - cue.y;
      final cd = math.sqrt(cx * cx + cy * cy);
      if (cd < 2) continue;
      final dot = (cx / cd) * ux + (cy / cd) * uy;
      if (dot < 0.3) continue;
      if (!_clear(cue.x, cue.y, gx, gy, 2 * r - 2, cue, t)) continue;
      if (!_clear(t.x, t.y, p.x, p.y, 2 * r - 2, t, t)) continue;
      final score = dot * 100 - (cd + d) * 0.04;
      if (best == null || score > best.score) {
        final sp = math.min(2000.0, math.max(700.0, 520 + (cd + d) * 1.25));
        best = ShotPlan(math.atan2(cy, cx), sp, score);
      }
    }
    if (best == null) {
      final dx = t.x - cue.x, dy = t.y - cue.y;
      final dist = math.sqrt(dx * dx + dy * dy);
      final sp = math.min(1500.0, 800 + dist * 0.6);
      return ShotPlan(math.atan2(dy, dx) + (rnd.nextDouble() - .5) * noise, sp, -1000);
    }
    return ShotPlan(best.angle + (rnd.nextDouble() - .5) * noise, best.speed, best.score);
  }

  /// "Qo'ldagi shar": kompyuter oq sharni eng qulay joyga qo'yadi
  void aiPlaceCue(math.Random rnd) {
    cue.potted = false;
    cue.vx = 0;
    cue.vy = 0;
    final ox = cue.x, oy = cue.y;
    double bestScore = -1e9, bx = ox, by = oy;
    bool found = false;
    for (double x = 90; x < w - 60; x += 70) {
      for (double y = 70; y < h - 40; y += 70) {
        if (!canPlace(x, y, cue)) continue;
        cue.x = x;
        cue.y = y;
        final s = planShot(rnd, noise: 0).score;
        if (s > bestScore) {
          bestScore = s;
          bx = x;
          by = y;
          found = true;
        }
      }
    }
    if (found) {
      cue.x = bx;
      cue.y = by;
    } else {
      cue.x = ox;
      cue.y = oy;
      if (!canPlace(ox, oy, cue)) placeCueDefault();
    }
  }
}
