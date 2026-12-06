import '../i18n.dart';
import '../game/games.dart';
import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'friends_service.dart';

/// Ilova yopilgan/fonda bo'lsa ham bildirishnoma kelishi uchun doimiy
/// (foreground) xizmat. Xizmat alohida isolate'da Firestore'ni tinglaydi.
class BgService {
  static const _prefEnabled = 'bg_service_enabled';
  static const _prefAsked = 'bg_battery_asked';
  static bool running = false;
  static bool _inited = false;

  static void _init() {
    if (_inited) return;
    _inited = true;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'nb_background',
        channelName: 'Fon xizmati',
        channelDescription: 'Chaqiriq va xabarlarni qabul qilish uchun',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  static Future<bool> get enabled async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_prefEnabled) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setEnabled(bool v) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_prefEnabled, v);
    } catch (_) {}
    if (v) {
      await start();
    } else {
      await stop();
    }
  }

  /// Foydalanuvchi yoqgan bo'lsa xizmatni ishga tushiradi
  static Future<void> ensureStarted() async {
    if (await enabled) await start();
  }

  static Future<void> start() async {
    try {
      _init();
      if (await FlutterForegroundTask.isRunningService) {
        running = true;
        return;
      }
      final perm = await FlutterForegroundTask.checkNotificationPermission();
      if (perm != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefAsked) != true) {
        await prefs.setBool(_prefAsked, true);
        if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
          await FlutterForegroundTask.requestIgnoreBatteryOptimization();
        }
      }
      await FlutterForegroundTask.startService(
        notificationTitle: 'Next Board',
        notificationText: tr('Do\u2018st chaqiriqlari va xabarlar kutilmoqda'),
        notificationIcon: NotificationIcon(metaDataName: 'uz.nextchess.org.NOTIFICATION_ICON'),
        callback: bgStartCallback,
      );
      running = await FlutterForegroundTask.isRunningService;
    } catch (_) {
      running = false;
    }
  }

  static Future<void> stop() async {
    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {}
    running = false;
  }

  /// Asosiy ilova oldingi planda ekanini xizmatga bildiradi
  /// (oldingi planda bo'lsa, xizmat bildirishnoma chiqarmaydi).
  static void setForeground(bool fg) {
    if (!running) return;
    try {
      FlutterForegroundTask.sendDataToTask(fg ? 'fg' : 'bg');
    } catch (_) {}
  }
}

@pragma('vm:entry-point')
void bgStartCallback() {
  FlutterForegroundTask.setTaskHandler(BgHandler());
}

/// Alohida isolate'da ishlaydi: Firestore'ni tinglaydi va bildirishnoma chiqaradi.
class BgHandler extends TaskHandler {
  final _plugin = FlutterLocalNotificationsPlugin();
  final List<StreamSubscription> _subs = [];
  final Map<String, int> _seen = {};
  StreamSubscription? _authSub;
  bool _fg = false;
  int _startedAt = 0;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    await LangCtl.load();
    try {
      await Firebase.initializeApp();
    } catch (_) {}
    try {
      await _plugin.initialize(const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_notify')));
    } catch (_) {}
    _authSub = FirebaseAuth.instance.authStateChanges().listen((u) {
      _unwatch();
      if (u != null) _watch();
    }, onError: (_) {});
  }

  void _watch() {
    _subs.add(FriendsService.incomingChallenges().listen(_onChallenges, onError: (_) {}));
    _subs.add(FriendsService.requests().listen(_onRequests, onError: (_) {}));
    _subs.add(FriendsService.myChats().listen(_onChats, onError: (_) {}));
  }

  void _unwatch() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _seen.clear();
  }

  @override
  void onReceiveData(Object data) {
    if (data == 'fg') _fg = true;
    if (data == 'bg') _fg = false;
  }

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    _authSub?.cancel();
    _unwatch();
  }

  int _nid(String id) => id.hashCode & 0x7fffffff;

  void _onChallenges(QuerySnapshot<Map<String, dynamic>> s) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final ch in s.docChanges) {
      if (ch.type == DocumentChangeType.removed) {
        // rad etilgan / bekor qilingan / qabul qilingan chaqiriq bildirishnomasini olib tashlash
        _plugin.cancel(_nid(ch.doc.id));
        continue;
      }
      if (ch.type != DocumentChangeType.added || _fg) continue;
      final c = ch.doc.data();
      if (c == null) continue;
      if (now - ((c['t'] ?? 0) as int) > 90000) continue;
      if (_seen.containsKey(ch.doc.id)) continue;
      _seen[ch.doc.id] = 1;
      _notify(
        ch.doc.id,
        'Do\u2018stingiz chaqiryapti!',
        '${c['fromName'] ?? 'Do\u2018st'} (@${c['fromUsername'] ?? ''}) sizni '
            '${gameNameLc('${c['game']}')} o\u2018yiniga chaqirmoqda',
        'c:${ch.doc.id}',
        timeout: 45000,
      );
    }
  }

  void _onRequests(List<Map<String, dynamic>> list) {
    if (_fg) return;
    for (final r in list) {
      final t = (r['t'] ?? 0) as int;
      if (t <= _startedAt) continue;
      final key = 'req:${r['uid']}';
      if (_seen[key] == t) continue;
      _seen[key] = t;
      _notify(
        key,
        'Yangi do\u2018st so\u2018rovi',
        '${r['name'] ?? 'Foydalanuvchi'} (@${r['username'] ?? ''}) sizni do\u2018st sifatida qo\u2018shmoqchi',
        'f:',
      );
    }
  }

  void _onChats(QuerySnapshot<Map<String, dynamic>> s) {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (_fg || me == null) return;
    for (final ch in s.docChanges) {
      if (ch.type == DocumentChangeType.removed) continue;
      final d = ch.doc.data();
      if (d == null) continue;
      final from = d['lastUid'] as String?;
      final t = (d['t'] ?? 0) as int;
      if (from == null || from == me || t <= _startedAt) continue;
      if (_seen[ch.doc.id] == t) continue;
      _seen[ch.doc.id] = t;
      _notify(ch.doc.id, '${d['lastName'] ?? 'Do\u2018st'}', '${d['last'] ?? ''}', 'm:$from');
    }
  }

  Future<void> _notify(String id, String title, String body, String payload, {int? timeout}) async {
    title = tr(title);
    if (!payload.startsWith('m:')) body = tr(body);
    try {
      await _plugin.show(
        _nid(id),
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'friends',
            'Do\u2018stlar',
            channelDescription: 'Chaqiriqlar, do\u2018st so\u2018rovlari va xabarlar',
            importance: Importance.max,
            priority: Priority.high,
            icon: 'ic_stat_notify',
            color: const Color(0xFFFFC53D),
            timeoutAfter: timeout,
          ),
        ),
        payload: payload,
      );
    } catch (_) {}
  }
}
