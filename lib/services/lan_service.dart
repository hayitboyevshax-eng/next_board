import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Hotspot / Wi-Fi (LAN) multiplayer uchun oddiy TCP protokol.
/// Internet shart emas: ikkala telefon bitta tarmoqda (hotspot) bo'lsa yetarli.
///
/// Xabarlar — har bir qatorda bitta JSON:
///   host -> hello  {t:'hello', name, game, hostWhite, busy}
///   client -> join {t:'join', name}
///   host -> start  {t:'start', name, game, hostWhite}
///   ikkalasi: move {t:'move', i, m} | resign | time | chat {x} | p (ping) | bye
const int kLanPort = 45454;

/// Bitta ulanish (qator-qator JSON). Xabarlar handler o'rnatilguncha navbatda saqlanadi.
class LanConn {
  final Socket _s;
  void Function(Map<String, dynamic> msg)? _onMessage;
  void Function()? _onClosed;
  final List<Map<String, dynamic>> _queue = [];
  Timer? _ping;
  DateTime _last = DateTime.now();
  bool closed = false;

  LanConn(this._s) {
    try {
      _s.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}
    _s
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_onLine, onDone: close, onError: (_) => close(), cancelOnError: true);
  }

  String get remoteIp => _s.remoteAddress.address;

  set onMessage(void Function(Map<String, dynamic> msg)? h) {
    _onMessage = h;
    if (h != null) {
      final q = List<Map<String, dynamic>>.from(_queue);
      _queue.clear();
      for (final m in q) {
        h(m);
      }
    }
  }

  set onClosed(void Function()? h) {
    _onClosed = h;
    if (h != null && closed) h();
  }

  void _onLine(String line) {
    _last = DateTime.now();
    if (line.trim().isEmpty) return;
    Map<String, dynamic> m;
    try {
      final d = jsonDecode(line);
      if (d is! Map) return;
      m = Map<String, dynamic>.from(d);
    } catch (_) {
      return;
    }
    if (m['t'] == 'p') return; // ping — faqat tirik ekanini bildiradi
    final h = _onMessage;
    if (h == null) {
      _queue.add(m);
    } else {
      h(m);
    }
  }

  void send(Map<String, dynamic> m) {
    if (closed) return;
    try {
      _s.write('${jsonEncode(m)}\n');
    } catch (_) {
      close();
    }
  }

  /// O'yin davomida ulanish tirikligini tekshirish (2 soniyada ping, 12 soniya jim bo'lsa uzildi).
  void startKeepAlive({int timeoutSec = 12}) {
    _ping?.cancel();
    _last = DateTime.now();
    _ping = Timer.periodic(const Duration(seconds: 2), (_) {
      if (closed) return;
      if (DateTime.now().difference(_last).inSeconds > timeoutSec) {
        close();
        return;
      }
      try {
        _s.write('{"t":"p"}\n');
      } catch (_) {
        close();
      }
    });
  }

  void close() {
    if (closed) return;
    closed = true;
    _ping?.cancel();
    final cb = _onClosed;
    try {
      _s.close(); // yozilmagan ma'lumotlar yuborilgach yopiladi
    } catch (_) {}
    Future.delayed(const Duration(seconds: 2), () {
      try {
        _s.destroy();
      } catch (_) {}
    });
    cb?.call();
  }
}

class LanPeer {
  final String ip, name, game;
  final bool hostWhite, busy;
  const LanPeer(this.ip, this.name, this.game, this.hostWhite, this.busy);
}

class LanNet {
  static const _skip = ['rmnet', 'ccmni', 'tun', 'ppp', 'dummy', 'clat', 'v4-', 'lo', 'ifb', 'rev_', 'docker', 'veth'];

  static bool _usable(String ifName) {
    final n = ifName.toLowerCase();
    for (final s in _skip) {
      if (n.startsWith(s)) return false;
    }
    return true;
  }

  /// Telefonning mahalliy tarmoqdagi IPv4 manzillari (hotspot yoqilgan bo'lsa — hotspot manzili).
  static Future<List<String>> localIps() async {
    final res = <String>[];
    try {
      final list = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      for (final i in list) {
        if (!_usable(i.name)) continue;
        for (final a in i.addresses) {
          if (!a.isLoopback && !a.address.startsWith('169.254.')) res.add(a.address);
        }
      }
    } catch (_) {}
    return res;
  }

  static String _prefix(String ip) => ip.substring(0, ip.lastIndexOf('.'));

  /// Tarmoqdagi (har bir /24 qism) ochiq xonalarni qidiradi.
  /// Har topilgan xona uchun [onFound] chaqiriladi.
  static Future<void> scan(void Function(LanPeer p) onFound, {bool Function()? cancelled}) async {
    final mine = await LanNet.localIps();
    final targets = <String>[];
    final seen = <String>{};
    for (final ip in mine) {
      final pre = _prefix(ip);
      if (!seen.add(pre)) continue;
      // .1 (hotspot egasi odatda shu manzilda) — birinchi
      final order = [1, ...List.generate(254, (i) => i + 1).where((i) => i != 1)];
      for (final i in order) {
        final t = '$pre.$i';
        if (t != ip) targets.add(t);
      }
    }
    const batch = 96;
    for (int s = 0; s < targets.length; s += batch) {
      if (cancelled?.call() ?? false) return;
      final part = targets.sublist(s, min(s + batch, targets.length));
      await Future.wait(part.map((ip) async {
        final p = await probe(ip, timeout: const Duration(milliseconds: 600));
        if (p != null && !(cancelled?.call() ?? false)) onFound(p);
      }));
    }
  }

  /// Bitta manzilni tekshirish: Next Board xonasi bormi?
  static Future<LanPeer?> probe(String ip, {Duration timeout = const Duration(seconds: 2)}) async {
    Socket? s;
    try {
      s = await Socket.connect(ip, kLanPort, timeout: timeout);
      final line = await s
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(milliseconds: 1000));
      final d = jsonDecode(line);
      if (d is Map && d['t'] == 'hello') {
        return LanPeer(ip, (d['name'] ?? 'O‘yinchi').toString(), (d['game'] ?? 'chess').toString(),
            d['hostWhite'] == true, d['busy'] == true);
      }
    } catch (_) {
    } finally {
      try {
        s?.destroy();
      } catch (_) {}
    }
    return null;
  }

  /// Xonaga ulanish. (ulanish, host nomi, host oq rangdami, o'yin turi) qaytaradi.
  static Future<(LanConn, String, bool, String, int)> join(String ip, String myName) async {
    final Socket sock;
    try {
      sock = await Socket.connect(ip.trim(), kLanPort, timeout: const Duration(seconds: 4));
    } catch (_) {
      throw 'Ulanib bo‘lmadi. IP manzilni va bir xil hotspotda ekaningizni tekshiring';
    }
    final c = LanConn(sock);
    final hello = Completer<Map<String, dynamic>>();
    final start = Completer<Map<String, dynamic>>();
    c.onMessage = (m) {
      if (m['t'] == 'hello' && !hello.isCompleted) {
        hello.complete(m);
      } else if ((m['t'] == 'start' || m['t'] == 'busy') && !start.isCompleted) {
        start.complete(m);
      }
    };
    c.onClosed = () {
      if (!hello.isCompleted) hello.completeError('Ulanish uzildi');
      if (!start.isCompleted) start.completeError('Ulanish uzildi');
    };
    try {
      final h = await hello.future.timeout(const Duration(seconds: 4));
      if (h['busy'] == true) throw 'Xona band';
      c.send({'t': 'join', 'name': myName});
      final st = await start.future.timeout(const Duration(seconds: 5));
      if (st['t'] == 'busy') throw 'Xona band';
      c.onMessage = null;
      c.onClosed = null;
      return (
        c,
        (st['name'] ?? 'Raqib').toString(),
        st['hostWhite'] == true,
        (st['game'] ?? h['game']).toString(),
        int.tryParse('${st['timeMs'] ?? h['timeMs']}') ?? 300000
      );
    } on TimeoutException {
      c.close();
      throw 'Host javob bermadi. Qayta urinib ko‘ring';
    } catch (e) {
      c.close();
      rethrow;
    }
  }
}

/// Xona egasi (host): portni tinglaydi, bitta raqibni qabul qiladi.
class LanHost {
  final String game, name;
  final bool hostWhite;
  final int timeMs;
  final void Function(LanConn conn, String peerName) onJoined;
  ServerSocket? _srv;
  LanConn? player;

  LanHost({required this.game, required this.name, required this.hostWhite, this.timeMs = 300000, required this.onJoined});

  Future<void> start() async {
    try {
      _srv = await ServerSocket.bind(InternetAddress.anyIPv4, kLanPort, shared: false);
    } catch (_) {
      throw 'Portni ochib bo‘lmadi. Ilovani qayta ishga tushiring';
    }
    _srv!.listen(_onSocket, onError: (_) {});
  }

  void _onSocket(Socket s) {
    final c = LanConn(s);
    final busy = player != null;
    c.send({'t': 'hello', 'v': 1, 'name': name, 'game': game, 'hostWhite': hostWhite, 'timeMs': timeMs, 'busy': busy});
    c.onMessage = (m) {
      if (m['t'] != 'join') return;
      if (player != null || _srv == null) {
        c.send({'t': 'busy'});
        c.close();
        return;
      }
      player = c;
      c.onMessage = null; // keyingi xabarlar o'yin ekrani o'rnatilguncha navbatda turadi
      c.send({'t': 'start', 'name': name, 'game': game, 'hostWhite': hostWhite, 'timeMs': timeMs});
      onJoined(c, (m['name'] ?? 'Raqib').toString());
    };
  }

  /// Tinglashni to'xtatadi. [keepPlayer] true bo'lsa raqib bilan ulanish saqlanadi.
  Future<void> stop({bool keepPlayer = false}) async {
    final s = _srv;
    _srv = null;
    try {
      await s?.close();
    } catch (_) {}
    if (!keepPlayer) player?.close();
  }
}
