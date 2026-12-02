import 'package:flutter/material.dart';

const kAppVersion = '1.9.0';
const kPackage = 'uz.nextchess.org';

class C {
  // Ko'zni charchatmaydigan yumshoq qora-kulrang palitra (sof qora/oq ishlatilmaydi)
  static const bg = Color(0xFF111215);
  static const card = Color(0xFF191B20);
  static const card2 = Color(0xFF23262D);
  static const line = Color(0x1AE6E9EF);
  static const muted = Color(0xFF9AA1AD);
  static const ink = Color(0xFFE9E7E2);
  static const gold = Color(0xFFE2B454);
  static const green = Color(0xFF5CC9A0);
  static const red = Color(0xFFE0645C);
}

ThemeData buildTheme() => ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: C.bg,
      useMaterial3: true,
      textTheme: ThemeData.dark().textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
      colorScheme: const ColorScheme.dark(
        primary: C.ink,
        onPrimary: C.bg,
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
        contentTextStyle: const TextStyle(color: C.ink),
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
