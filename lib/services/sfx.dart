import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// O'yin ovozlari: yurish, urish (yeyish) va o'yin tugashi.
class Sfx {
  static bool enabled = true;
  static bool _loaded = false;
  static final List<AudioPlayer> _pool = [];
  static int _next = 0;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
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
    if (!enabled) return;
    try {
      if (delayMs > 0) await Future.delayed(Duration(milliseconds: delayMs));
      if (!enabled) return;
      await _ensurePool();
      if (_pool.isEmpty) return;
      final p = _pool[_next++ % _pool.length];
      await p.stop();
      await p.play(AssetSource('sounds/$file.wav'), volume: volume);
    } catch (_) {}
  }

  // Ovoz balandligi pasaytirilgan (1.0 = to'liq). delayMs — dona qo'nganda eshitilishi uchun
  static void move({int delayMs = 0}) => _play('move', .38, delayMs);
  static void capture({int delayMs = 0}) => _play('capture', .5, delayMs);
  /// O'yin tugash ovozi. Qaytgan Future ovoz oxirigacha yangrab bo'lgach (end.wav ~0.7s) tugaydi —
  /// natija ekrani shundan keyin ochiladi.
  static Future<void> end() async {
    if (!enabled) return;
    _play('end', .45, 0);
    await Future.delayed(const Duration(milliseconds: 850));
  }
}
