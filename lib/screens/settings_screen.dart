import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../i18n.dart';
import '../services/auth_service.dart';
import '../services/bg_service.dart';
import '../services/sfx.dart';
import '../services/user_service.dart';
import '../services/shop_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'admin_screen.dart';
import 'profile_screen.dart';

const kTelegramUrl = 'https://t.me/next_board';
const kTelegramText = 't.me/next_board';

Future<void> _openTelegram(BuildContext context) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(kTelegramUrl), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    await Clipboard.setData(const ClipboardData(text: kTelegramUrl));
    if (context.mounted) toast(context, 'Havola nusxalandi');
  }
}

Future<void> _pickLang(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 14),
        const Text('Tilni tanlang', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        for (final l in AppLang.values)
          ListTile(
            title: Text(LangCtl.names[l]!, style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: LangCtl.lang.value == l ? Icon(Icons.check_circle_rounded, color: C.gold) : null,
            onTap: () {
              Navigator.pop(ctx);
              LangCtl.set(l);
            },
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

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
                    subtitle: Text(u.isAnonymous ? 'Mehmon akkaunt' : (s.data?['username'] != null ? '@${s.data!['username']}' : (AuthService.usernameOf(u) != null ? '@${AuthService.usernameOf(u)}' : (u.email ?? ''))),
                        style: TextStyle(color: C.muted)),
                    trailing: const Icon(Icons.edit_outlined, size: 20),
                    onTap: () => editName(context, u.uid, name),
                  ),
                );
              },
            ),
          if (AuthService.isAdmin) ...[
            const SizedBox(height: 12),
            AppCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(Icons.admin_panel_settings_rounded, color: C.gold),
                title: const Text('Admin panel', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Tanga, yulduz, reyting va boshqalar', style: TextStyle(color: C.muted)),
                trailing: Icon(Icons.chevron_right_rounded, color: C.muted),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen())),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const _ThemePicker(),
          const SizedBox(height: 12),
          const _BgSwitch(),
          const SizedBox(height: 12),
          const _SfxSwitch(),
          const SizedBox(height: 12),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.language_rounded),
                title: const Text('Til'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(LangCtl.label, style: TextStyle(color: C.muted)),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
                onTap: () => _pickLang(context),
              ),
              Divider(height: 1, color: C.line),
              ListTile(
                leading: const Icon(Icons.send_rounded),
                title: const Text('Telegram kanal'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(kTelegramText, style: const TextStyle(color: Color(0xFF4DA3E8), fontWeight: FontWeight.w600)),
                  const SizedBox(width: 4),
                  const Icon(Icons.open_in_new_rounded, size: 16, color: Color(0xFF4DA3E8)),
                ]),
                onTap: () => _openTelegram(context),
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
                    child: Text('Ha, chiqish', style: TextStyle(color: C.red)),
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
        subtitle: Text('Yurish, urish va o\u2018yin tugashi ovozi',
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
        subtitle: Text(
          'Ilova yopiq bo\u2018lsa ham chaqiriq va xabarlar keladi. Telefon sozlamalarida '
          '\u201CAvtomatik ishga tushirish\u201D va \u201CBatareya cheklovsiz\u201D ni yoqing.',
          style: TextStyle(color: C.muted, fontSize: 12),
        ),
      ),
    );
  }
}

class _ThemePicker extends StatelessWidget {
  const _ThemePicker();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeCtl.mode,
        builder: (c, m, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.contrast_rounded),
            SizedBox(width: 16),
            Text('Mavzu', style: TextStyle(fontSize: 16)),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded, size: 17), label: Text('Tizim')),
                ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined, size: 17), label: Text('Yorug\u2018')),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined, size: 17), label: Text('Qorong\u2018u')),
              ],
              selected: {m},
              onSelectionChanged: (s) => ThemeCtl.set(s.first),
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: C.ink,
                backgroundColor: C.card2,
                selectedForegroundColor: C.onInk,
                selectedBackgroundColor: C.ink,
                side: BorderSide(color: C.line),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
