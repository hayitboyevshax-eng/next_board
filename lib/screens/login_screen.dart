import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' as w show Text;
import '../data/countries.dart';
import '../services/auth_service.dart';
import 'clan_screen.dart' show pickCountry;
import '../theme.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen();
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final name = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController();
  bool register = false, busy = false, hide = true;
  String? error;
  String? country; // ro'yxatdan o'tishda tanlangan davlat kodi

  Future<void> _run(Future<void> Function() f) async {
    FocusScope.of(context).unfocus();
    setState(() { busy = true; error = null; });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => error = AuthService.errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _submit() {
    final un = email.text.trim().toLowerCase();
    if (un.isEmpty || pass.text.isEmpty) {
      setState(() => error = 'Username va parolni kiriting');
      return;
    }
    if (!AuthService.usernameRe.hasMatch(un)) {
      setState(() => error = 'Username 3-20 ta belgi: a-z, 0-9, _ yoki .');
      return;
    }
    if (register && country == null) {
      setState(() => error = 'Davlatingizni tanlang');
      return;
    }
    if (register && pass.text.length < 6) {
      setState(() => error = 'Parol kamida 6 ta belgidan iborat bo\u2018lsin');
      return;
    }
    _run(() => register
        ? AuthService.register(name.text, un, pass.text, country: country)
        : AuthService.signIn(un, pass.text));
  }

  Future<void> _pickCountry() async {
    FocusScope.of(context).unfocus();
    final c = await pickCountry(context, selected: country, title: 'Qaysi davlatdansiz?');
    if (c != null && mounted) setState(() { country = c; error = null; });
  }

  Widget _countryField() => GestureDetector(
        onTap: busy ? null : _pickCountry,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.line),
          ),
          child: Row(children: [
            Icon(Icons.public_rounded, color: C.muted, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: country == null
                  ? Text('Davlatingizni tanlang', style: TextStyle(color: C.muted, fontSize: 16))
                  : Row(children: [
                      w.Text(flagOf(country), style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 10),
                      Flexible(child: Text(countryName(country), overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16))),
                    ]),
            ),
            Icon(Icons.arrow_drop_down_rounded, color: C.muted),
          ]),
        ),
      );

  InputDecoration _dec(String hint, IconData icon, {Widget? suffix}) => InputDecoration(
        hintText: tr(hint),
        hintStyle: TextStyle(color: C.muted),
        prefixIcon: Icon(icon, color: C.muted, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: C.card,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: C.line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: C.line)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: C.muted)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        Positioned(
          right: -60, top: 110,
          child: Text('\u265E\uFE0E',
              style: TextStyle(fontSize: 340, color: C.ink.withOpacity(.05))),
        ),
        Positioned(
          left: -50, bottom: 40,
          child: Text('\u265A\uFE0E',
              style: TextStyle(fontSize: 260, color: C.ink.withOpacity(.04))),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(children: [
                  const Crown(size: 64),
                  const SizedBox(height: 6),
                  const Text('NEXT BOARD',
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                  const SizedBox(height: 4),
                  Text('Play \u2022 Think \u2022 Win', style: TextStyle(color: C.muted, fontSize: 16)),
                  const SizedBox(height: 32),
                  if (register) ...[
                    TextField(controller: name, textCapitalization: TextCapitalization.words,
                        decoration: _dec('Ismingiz (ixtiyoriy)', Icons.person_outline_rounded)),
                    const SizedBox(height: 12),
                  ],
                  if (register) ...[
                    _countryField(),
                    const SizedBox(height: 12),
                  ],
                  TextField(controller: email, autocorrect: false, enableSuggestions: false,
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_.]'))],
                      decoration: _dec('Username', Icons.alternate_email_rounded)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pass,
                    obscureText: hide,
                    onSubmitted: (_) => _submit(),
                    decoration: _dec('Parol', Icons.lock_outline_rounded,
                        suffix: IconButton(
                          icon: Icon(hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              color: C.muted, size: 20),
                          onPressed: () => setState(() => hide = !hide),
                        )),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(error!, textAlign: TextAlign.center,
                          style: TextStyle(color: C.red, fontSize: 13)),
                    ),
                  const SizedBox(height: 18),
                  WhiteButton(register ? 'Ro\u2018yxatdan o\u2018tish' : 'Kirish', _submit, loading: busy),
                  TextButton(
                    onPressed: busy ? null : () => setState(() { register = !register; error = null; }),
                    child: Text(
                      register ? 'Akkauntingiz bormi? Kirish' : 'Akkaunt yo\u2018qmi? Ro\u2018yxatdan o\u2018ting',
                      style: TextStyle(color: C.soft),
                    ),
                  ),
                  Row(children: [
                    Expanded(child: Divider(color: C.line)),
                    Padding(padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text('yoki', style: TextStyle(color: C.muted))),
                    Expanded(child: Divider(color: C.line)),
                  ]),
                  const SizedBox(height: 14),
                  WhiteButton('Google bilan kirish', busy ? null : () => _run(AuthService.google),
                      icon: Container(
                        width: 24, height: 24,
                        decoration: BoxDecoration(color: C.ink, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: const Text('G',
                            style: TextStyle(color: Color(0xFF4285F4), fontWeight: FontWeight.w900, fontSize: 17)),
                      )),
                  const SizedBox(height: 10),
                  DarkButton('Mehmon sifatida davom etish', busy ? null : () => _run(AuthService.guest),
                      icon: Icons.person_outline_rounded),
                  const SizedBox(height: 26),
                  Text('v$kAppVersion', style: TextStyle(color: C.muted, fontSize: 12)),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
