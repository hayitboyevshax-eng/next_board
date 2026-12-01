import 'package:flutter/material.dart';

const kAppVersion = '1.4.5';
const kPackage = 'uz.nextchess.org';

class C {
  static const bg = Color(0xFF0A0A0B);
  static const card = Color(0xFF151517);
  static const card2 = Color(0xFF1E1E21);
  static const line = Color(0x1FFFFFFF);
  static const muted = Color(0xFF8E8E93);
  static const gold = Color(0xFFFFC53D);
  static const green = Color(0xFF34D399);
  static const red = Color(0xFFEF4444);
}

ThemeData buildTheme() => ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: C.bg,
      useMaterial3: true,
      colorScheme: const ColorScheme.dark(
        primary: Colors.white,
        secondary: C.gold,
        surface: C.card,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: C.bg,
        elevation: 0,
        centerTitle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: C.card2,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );

void toast(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}
