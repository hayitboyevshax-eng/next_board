import '../game/games.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../screens/friend_chat_screen.dart';
import '../screens/vs_invite_screen.dart';
import 'bg_service.dart';
import 'friends_service.dart';
import 'user_service.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

/// Do'st chaqiriqlari, do'st so'rovlari va xabarlar uchun bildirishnomalar.
/// Ilova ochiq bo'lsa ilova ichida (VS oynasi / snackbar), fonda bo'lsa
/// telefon bildirishnomasi sifatida ko'rsatiladi.
class Notifier with WidgetsBindingObserver {
  Notifier._();
  static final Notifier instance = Notifier._();

  final _plugin = FlutterLocalNotificationsPlugin();
  final List<StreamSubscription> _subs = [];
  final Map<String, int> _seenChat = {};
  bool _ready = false, _running = false, _vsOpen = false;
  int _startedAt = 0;
  Map<String, dynamic>? _pending;

  /// Hozir ochiq turgan chatdagi do'st uid'si (shu chat uchun bildirishnoma chiqmaydi)
  String? openChatWith;

  bool get _foreground {
    final s = WidgetsBinding.instance.lifecycleState;
    return s == null || s == AppLifecycleState.resumed;
  }

  Future<void> init() async {
    if (_ready) return;
    try {
      await _plugin.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('ic_stat_notify')),
        onDidReceiveNotificationResponse: _onTap,
      );
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {}
  }

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _startedAt = DateTime.now().millisecondsSinceEpoch;
    await init();
    if (!_running) return;
    WidgetsBinding.instance.addObserver(this);
    _subs.add(FriendsService.incomingChallenges().listen(_onChallenges, onError: (_) {}));
    _subs.add(FriendsService.requests().listen(_onRequests, onError: (_) {}));
    _subs.add(FriendsService.myChats().listen(_onChats, onError: (_) {}));
    await BgService.ensureStarted();
    BgService.setForeground(_foreground);
    _handleLaunch();
  }

  /// Bildirishnoma bosilib ilova ochilgan bo'lsa, tegishli ekranni ochadi
  Future<void> _handleLaunch() async {
    try {
      final d = await _plugin.getNotificationAppLaunchDetails();
      final r = d?.notificationResponse;
      if (d != null && d.didNotificationLaunchApp && r != null) {
        await Future.delayed(const Duration(milliseconds: 800));
        _onTap(r);
      }
    } catch (_) {}
  }

  void stop() {
    _running = false;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _seenChat.clear();
    _pending = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    BgService.setForeground(state == AppLifecycleState.resumed);
    if (state != AppLifecycleState.resumed) return;
    _plugin.cancelAll();
    final p = _pending;
    _pending = null;
    if (p != null && _fresh(p)) _showVs(p);
  }

  bool _fresh(Map<String, dynamic> c) =>
      DateTime.now().millisecondsSinceEpoch - ((c['t'] ?? 0) as int) < 90000;

  // ---------- chaqiriqlar ----------
  void _onChallenges(QuerySnapshot<Map<String, dynamic>> s) {
    for (final ch in s.docChanges) {
      if (ch.type != DocumentChangeType.added) continue;
      final data = ch.doc.data();
      if (data == null) continue;
      final c = <String, dynamic>{...data, 'id': ch.doc.id};
      if (!_fresh(c)) continue;
      if (_foreground) {
        _showVs(c);
      } else {
        _pending = c;
        _notify(
          ch.doc.id,
          'Do\u2018stingiz chaqiryapti!',
          '${c['fromName'] ?? 'Do\u2018st'} (@${c['fromUsername'] ?? ''}) sizni '
              '${gameNameLc('${c['game']}')} o\u2018yiniga chaqirmoqda',
          'c:${ch.doc.id}',
        );
      }
    }
  }

  void _showVs(Map<String, dynamic> c) {
    if (_vsOpen) return;
    final nav = navKey.currentState;
    if (nav == null) return;
    _vsOpen = true;
    nav
        .push(PageRouteBuilder<void>(
          opaque: true,
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (_, __, ___) => VsInviteScreen(c: c),
          transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
        ))
        .whenComplete(() => _vsOpen = false);
  }

  // ---------- do'st so'rovlari ----------
  void _onRequests(List<Map<String, dynamic>> list) {
    for (final r in list) {
      final t = (r['t'] ?? 0) as int;
      if (t <= _startedAt) continue;
      final key = 'req:${r['uid']}';
      if (_seenChat[key] == t) continue;
      _seenChat[key] = t;
      _alert(
        key,
        'Yangi do\u2018st so\u2018rovi',
        '${r['name'] ?? 'Foydalanuvchi'} (@${r['username'] ?? ''}) sizni do\u2018st sifatida qo\u2018shmoqchi',
        'f:',
      );
    }
  }

  // ---------- chat ----------
  void _onChats(QuerySnapshot<Map<String, dynamic>> s) {
    final me = FriendsService.uid;
    for (final ch in s.docChanges) {
      if (ch.type == DocumentChangeType.removed) continue;
      final d = ch.doc.data();
      if (d == null) continue;
      final from = d['lastUid'] as String?;
      final t = (d['t'] ?? 0) as int;
      if (from == null || from == me || t <= _startedAt) continue;
      if (_seenChat[ch.doc.id] == t) continue;
      _seenChat[ch.doc.id] = t;
      if (openChatWith == from && _foreground) continue;
      _alert(ch.doc.id, '${d['lastName'] ?? 'Do\u2018st'}', '${d['last'] ?? ''}', 'm:$from');
    }
  }

  // ---------- ko'rsatish ----------
  void _alert(String id, String title, String body, String payload) {
    title = tr(title);
    if (!payload.startsWith('m:')) body = tr(body); // chat xabari — foydalanuvchi matni, o'girilmaydi
    if (_foreground) {
      final ctx = navKey.currentContext;
      if (ctx == null) return;
      final m = ScaffoldMessenger.maybeOf(ctx);
      m
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('$title\n$body', maxLines: 2, overflow: TextOverflow.ellipsis),
          duration: const Duration(seconds: 4),
        ));
    } else {
      _notify(id, title, body, payload);
    }
  }

  Future<void> _notify(String id, String title, String body, String payload) async {
    if (!_ready || BgService.running) return; // fon xizmati o'zi chiqaradi
    try {
      await _plugin.show(
        id.hashCode & 0x7fffffff,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'friends',
            'Do\u2018stlar',
            channelDescription: 'Chaqiriqlar, do\u2018st so\u2018rovlari va xabarlar',
            importance: Importance.max,
            priority: Priority.high,
            icon: 'ic_stat_notify',
            color: Color(0xFFFFC53D),
          ),
        ),
        payload: payload,
      );
    } catch (_) {}
  }

  Future<void> _onTap(NotificationResponse r) async {
    final p = r.payload ?? '';
    if (p.startsWith('c:')) {
      final c = await FriendsService.challengeOnce(p.substring(2));
      if (c != null && c['status'] == 'pending' && _fresh(c)) _showVs(c);
    } else if (p.startsWith('m:')) {
      final uid = p.substring(2);
      final d = (await UserService.ref(uid).get()).data();
      final nav = navKey.currentState;
      if (nav == null) return;
      nav.push(MaterialPageRoute(
          builder: (_) => FriendChatScreen(
              friendUid: uid, name: (d?['name'] ?? 'Do\u2018st') as String, photo: d?['photo'] as String?)));
    }
  }
}
