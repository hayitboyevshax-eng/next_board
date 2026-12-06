import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// O'yin ovozlari: yurish, urish (yeyish) va o'yin tugashi.
class Sfx {
  static bool enabled = true;
  static bool _foreground = true;
  static bool _observing = false;
  static final _Lifecycle _observer = _Lifecycle();

  /// Ilova fonda/yopilgan bo'lsa ovoz chiqmaydi, chalinayotgani ham darhol to'xtatiladi
  static void _setForeground(bool v) {
    _foreground = v;
    if (!v) stopAll();
  }

  static void stopAll() {
    for (final p in [..._pool, ..._bpool]) {
      try {
        p.stop();
      } catch (_) {}
    }
  }

  static bool _loaded = false;
  static final List<AudioPlayer> _pool = [];
  static int _next = 0;

  // Billiard uchun alohida pul: zarbalar bir-birining ustiga tushishi mumkin
  static final List<AudioPlayer> _bpool = [];
  static int _bnext = 0;
  static int _hitVar = 0;

  static Future<void> _ensureBPool() async {
    if (_bpool.isNotEmpty || !enabled) return;
    try {
      for (int i = 0; i < 6; i++) {
        final p = AudioPlayer();
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        _bpool.add(p);
      }
    } catch (_) {}
  }

  static Future<void> _playB(String file, double volume) async {
    if (!enabled || !_foreground) return;
    try {
      await _ensureBPool();
      if (_bpool.isEmpty) return;
      final p = _bpool[_bnext++ % _bpool.length];
      await p.stop();
      await p.play(AssetSource('sounds/$file.wav'), volume: volume.clamp(0.0, 1.0));
    } catch (_) {}
  }

  static double _vol(double strength, double lo, double hi) =>
      (lo + (hi - lo) * (strength / 1400).clamp(0.0, 1.0));

  /// Shar–shar to'qnashuvi (haqiqiy "tak"). strength — to'qnashuv tezligi.
  static void billiardHit(double strength) {
    _hitVar = (_hitVar + 1) % 3;
    _playB('bil_hit${_hitVar + 1}', _vol(strength, .25, 1.0));
  }

  /// Kiy oq sharga urilganda
  static void billiardCue(double strength) => _playB('bil_cue', _vol(strength, .35, 1.0));

  /// Shar bortga (rezina) urilganda
  static void billiardCushion(double strength) => _playB('bil_cushion', _vol(strength, .15, .75));

  /// Shar cho'ntakka tushganda
  static void billiardPot() => _playB('bil_pot', .9);

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    if (!_observing) {
      _observing = true;
      WidgetsBinding.instance.addObserver(_observer);
      final st = WidgetsBinding.instance.lifecycleState;
      _foreground = st == null || st == AppLifecycleState.resumed;
    }
    try {
      final p = await SharedPreferences.getInstance();
      enabled = p.getBool('sfx') ?? true;
    } catch (_) {}
    _ensurePool(); // birinchi yurishda kechikmasligi uchun oldindan tayyorlab qo'yamiz
  }

  static Future<void> _ensurePool() async {
    if (_pool.isNotEmpty || !enabled) return;
    try {
      for (int i = 0; i < 3; i++) {
        final p = AudioPlayer();
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        _pool.add(p);
      }
    } catch (_) {}
  }

  static Future<void> setEnabled(bool v) async {
    enabled = v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('sfx', v);
    } catch (_) {}
  }

  static Future<void> _play(String file, double volume, int delayMs) async {
    if (!enabled || !_foreground) return;
    try {
      if (delayMs > 0) await Future.delayed(Duration(milliseconds: delayMs));
      if (!enabled || !_foreground) return;
      await _ensurePool();
      if (_pool.isEmpty) return;
      final p = _pool[_next++ % _pool.length];
      await p.stop();
      await p.play(AssetSource('sounds/$file.wav'), volume: volume);
    } catch (_) {}
  }

  // Ovoz balandligi pasaytirilgan (1.0 = to'liq). delayMs — dona qo'nganda eshitilishi uchun
  static void move({int delayMs = 0}) => _play('move', .30, delayMs);
  static void capture({int delayMs = 0}) => _play('capture', .5, delayMs);
  /// O'yin tugash ovozi. Qaytgan Future ovoz oxirigacha yangrab bo'lgach (end.wav ~0.7s) tugaydi —
  /// natija ekrani shundan keyin ochiladi.
  static Future<void> end() async {
    if (!enabled || !_foreground) return;
    _play('end', .45, 0);
    await Future.delayed(const Duration(milliseconds: 850));
  }
}

class _Lifecycle with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    Sfx._setForeground(state == AppLifecycleState.resumed);
  }
}
