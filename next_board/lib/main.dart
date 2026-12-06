import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart' hide Text;
import 'i18n.dart';
import 'package:flutter/services.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'services/notifier.dart';
import 'services/sfx.dart';
import 'services/user_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.bg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  Sfx.load();
  await LangCtl.load();
  String? err;
  try {
    await Firebase.initializeApp();
  } catch (e) {
    err = e.toString();
  }
  runApp(NextBoardApp(initError: err));
}

/// Status bar va navigatsiya paneli ranglarini joriy mavzuga moslash
void applySystemUi() {
  final icons = C.isDark ? Brightness.light : Brightness.dark;
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: C.isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: C.bg,
    systemNavigationBarIconBrightness: icons,
  ));
}

class NextBoardApp extends StatefulWidget {
  final String? initError;
  const NextBoardApp({this.initError});
  @override
  State<NextBoardApp> createState() => _NextBoardAppState();
}

class _NextBoardAppState extends State<NextBoardApp> with WidgetsBindingObserver {
  String? get initError => widget.initError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ThemeCtl.mode.addListener(_changed);
  }

  @override
  void dispose() {
    ThemeCtl.mode.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (ThemeCtl.mode.value == ThemeMode.system) _changed();
  }

  void _changed() {
    final d = ThemeCtl.resolveDark();
    if (d == C.isDark) return;
    C.isDark = d;
    applySystemUi();
    ThemeCtl.rebuildAll(); // C.* statik ranglar: const vidjetlar ham yangilansin
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Next Board',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(C.isDark),
      themeAnimationDuration: Duration.zero,
      navigatorKey: navKey,
      home: initError != null
          ? Scaffold(body: Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Firebase xatosi:\n$initError', textAlign: TextAlign.center))))
          : const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate();
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Scaffold(body: Center(child: CircularProgressIndicator(color: C.ink)));
        }
        final u = snap.data;
        if (u == null) return const LoginScreen();
        return _Boot(key: ValueKey(u.uid), user: u);
      },
    );
  }
}

class _Boot extends StatefulWidget {
  final User user;
  const _Boot({super.key, required this.user});
  @override
  State<_Boot> createState() => _BootState();
}

class _BootState extends State<_Boot> {
  late final Future<void> f = UserService.ensure(widget.user);
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: f,
      builder: (c, s) {
        if (s.connectionState != ConnectionState.done) {
          return Scaffold(body: Center(child: CircularProgressIndicator(color: C.ink)));
        }
        if (s.hasError) {
          return Scaffold(body: Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Ma\u2018lumotlar bazasiga ulanib bo\u2018lmadi.\nFirestore yoqilganini va qoidalarni tekshiring.\n\n${s.error}',
                textAlign: TextAlign.center))));
        }
        return const Shell();
      },
    );
  }
}
