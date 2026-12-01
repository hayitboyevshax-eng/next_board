import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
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
                    leading: Avatar(name, photo: s.data?['photo'], size: 42),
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
            Navigator.popUntil(context, (r) => r.isFirst);
            await AuthService.signOut();
          }, icon: Icons.logout_rounded),
          const SizedBox(height: 20),
        ]),
      ),
    );
  }
}
