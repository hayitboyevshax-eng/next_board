import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/bg_service.dart';
import '../services/sfx.dart';
import '../services/user_service.dart';
import '../services/shop_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen();
  @override
  Widget build(BuildContext context) {
    final u = AuthService.user;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          const TopBar('Sozlamalar'),
          if (u != null)
            StreamBuilder<Map<String, dynamic>?>(
              stream: UserService.watch(u.uid),
              builder: (c, s) {
                final name = (s.data?['name'] ?? u.displayName ?? 'Player') as String;
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: Avatar(name, photo: s.data?['photo'], size: 42, frame: s.data?['frame']),
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(u.isAnonymous ? 'Mehmon akkaunt' : (AuthService.usernameOf(u) != null ? '@${AuthService.usernameOf(u)}' : (u.email ?? '')),
                        style: const TextStyle(color: C.muted)),
                    trailing: const Icon(Icons.edit_outlined, size: 20),
                    onTap: () => editName(context, u.uid, name),
                  ),
                );
              },
            ),
          const SizedBox(height: 12),
          const _BgSwitch(),
          const SizedBox(height: 12),
          const _SfxSwitch(),
          const SizedBox(height: 12),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: const [
              ListTile(
                leading: Icon(Icons.language_rounded),
                title: Text('Til'),
                trailing: Text('O\u2018zbekcha', style: TextStyle(color: C.muted)),
              ),
              Divider(height: 1, color: C.line),
              ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text('Versiya'),
                trailing: Text(kAppVersion, style: TextStyle(color: C.muted)),
              ),
              Divider(height: 1, color: C.line),
              ListTile(
                leading: Icon(Icons.android_rounded),
                title: Text('Paket'),
                trailing: Text(kPackage, style: TextStyle(color: C.muted)),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          DarkButton('Hisobdan chiqish', () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Hisobdan chiqish'),
                content: const Text('Rostdan ham hisobingizdan chiqmoqchimisiz?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Yo\u2018q')),
                  TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Ha, chiqish', style: TextStyle(color: C.red)),
                  ),
                ],
              ),
            );
            if (ok != true || !context.mounted) return;
            Navigator.popUntil(context, (r) => r.isFirst);
            await AuthService.signOut();
          }, icon: Icons.logout_rounded),
          const SizedBox(height: 20),
        ]),
      ),
    );
  }
}

class _SfxSwitch extends StatefulWidget {
  const _SfxSwitch();
  @override
  State<_SfxSwitch> createState() => _SfxSwitchState();
}

class _SfxSwitchState extends State<_SfxSwitch> {
  bool on = Sfx.enabled;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: SwitchListTile(
        value: on,
        onChanged: (v) {
          setState(() => on = v);
          Sfx.setEnabled(v);
          if (v) Sfx.move();
        },
        secondary: const Icon(Icons.volume_up_outlined),
        title: const Text('O\u2018yin ovozlari'),
        subtitle: const Text('Yurish, urish va o\u2018yin tugashi ovozi',
            style: TextStyle(color: C.muted, fontSize: 12)),
      ),
    );
  }
}

class _BgSwitch extends StatefulWidget {
  const _BgSwitch();
  @override
  State<_BgSwitch> createState() => _BgSwitchState();
}

class _BgSwitchState extends State<_BgSwitch> {
  bool? on;

  @override
  void initState() {
    super.initState();
    BgService.enabled.then((v) {
      if (mounted) setState(() => on = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: SwitchListTile(
        value: on ?? true,
        onChanged: on == null
            ? null
            : (v) async {
                setState(() => on = v);
                await BgService.setEnabled(v);
              },
        secondary: const Icon(Icons.notifications_active_outlined),
        title: const Text('Fonda doimiy ishlash'),
        subtitle: const Text(
          'Ilova yopiq bo\u2018lsa ham chaqiriq va xabarlar keladi. Telefon sozlamalarida '
          '\u201CAvtomatik ishga tushirish\u201D va \u201CBatareya cheklovsiz\u201D ni yoqing.',
          style: TextStyle(color: C.muted, fontSize: 12),
        ),
      ),
    );
  }
}
