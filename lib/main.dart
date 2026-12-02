import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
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
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.bg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  Sfx.load();
  String? err;
  try {
    await Firebase.initializeApp();
  } catch (e) {
    err = e.toString();
  }
  runApp(NextBoardApp(initError: err));
}

class NextBoardApp extends StatelessWidget {
  final String? initError;
  const NextBoardApp({this.initError});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Next Board',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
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
          return const Scaffold(body: Center(child: CircularProgressIndicator(color: Colors.white)));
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
          return const Scaffold(body: Center(child: CircularProgressIndicator(color: Colors.white)));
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
