import 'package:flutter/material.dart' hide Text;
import 'i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kAppVersion = '1.11.0';
const kPackage = 'uz.nextchess.org';

/// Ilova mavzusi: system / yorug' / qorong'u. Tanlov saqlanadi.
class ThemeCtl {
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.system);
  static const _k = 'theme_mode';

  static Future<void> load() async {
    try {
      final v = (await SharedPreferences.getInstance()).getString(_k);
      mode.value = v == 'light' ? ThemeMode.light : v == 'dark' ? ThemeMode.dark : ThemeMode.system;
    } catch (_) {}
  }

  static Future<void> set(ThemeMode m) async {
    mode.value = m;
    try {
      await (await SharedPreferences.getInstance()).setString(
          _k, m == ThemeMode.light ? 'light' : m == ThemeMode.dark ? 'dark' : 'system');
    } catch (_) {}
  }

  /// Hozirgi haqiqiy yorqinlik (system bo'lsa telefon sozlamasi bo'yicha)
  static bool resolveDark() {
    switch (mode.value) {
      case ThemeMode.dark:
        return true;
      case ThemeMode.light:
        return false;
      case ThemeMode.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    }
  }

  /// Butun daraxtni qayta qurish (C.* ranglari statik bo'lgani uchun, const vidjetlar ham yangilansin)
  static void rebuildAll() {
    void v(Element e) {
      e.markNeedsBuild();
      e.visitChildren(v);
    }
    WidgetsBinding.instance.rootElement?.visitChildren(v);
  }
}

class C {
  static bool isDark = true;
  static Color _p(int dark, int light) => Color(isDark ? dark : light);

  // Qorong'u: yumshoq qora-kulrang. Yorug': iliq "qog'oz" tusi, sof oq YO'Q (ko'zni charchatmaydi).
  static Color get bg => _p(0xFF111215, 0xFFE6E2D9);
  static Color get card => _p(0xFF191B20, 0xFFEFECE4);
  static Color get card2 => _p(0xFF23262D, 0xFFDAD6CB);
  static Color get line => _p(0x1AE6E9EF, 0x262B2F38);
  static Color get muted => _p(0xFF9AA1AD, 0xFF666B76);
  static Color get ink => _p(0xFFE9E7E2, 0xFF2A2C31);
  static Color get gold => _p(0xFFE2B454, 0xFF9C7410);
  static Color get green => _p(0xFF5CC9A0, 0xFF2B8A66);
  static Color get red => _p(0xFFE0645C, 0xFFC0443C);

  /// ink rangli fon ustidagi matn/ikonka rangi (tanlangan tugma, aktiv vaqt va h.k.)
  static Color get onInk => _p(0xFF111215, 0xFFEFECE4);
  /// Ikkilamchi matn (avval Colors.white70)
  static Color get soft => _p(0xB3FFFFFF, 0xB32A2C31);
  /// Karta ustidagi yengil gradient boshlanishi
  static Color get top => _p(0xFF26262B, 0xFFF1EEE6);
  static Color get deep => _p(0xFF111113, 0xFFDDD9CE);
  static Color get bg2 => _p(0xFF17171B, 0xFFEBE7DE);
}

ThemeData buildTheme(bool dark) {
  final base = dark ? ThemeData.dark() : ThemeData.light();
  return ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: C.bg,
    useMaterial3: true,
    // InkSparkle (shader) past qurilmalarda qotadi; oddiy ripple ancha yengil
    splashFactory: InkRipple.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    canvasColor: C.bg,
    dividerColor: C.line,
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    iconTheme: IconThemeData(color: C.ink),
    colorScheme: (dark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
      primary: C.ink,
      onPrimary: C.onInk,
      secondary: C.gold,
      surface: C.card,
      onSurface: C.ink,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: C.bg,
      foregroundColor: C.ink,
      elevation: 0,
      centerTitle: true,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? C.onInk : C.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? C.ink : C.card2),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.card2,
      contentTextStyle: TextStyle(color: C.ink),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}

void toast(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}
