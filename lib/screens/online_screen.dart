import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import '../game/games.dart';
import '../services/auth_service.dart';
import '../services/room_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../services/friends_service.dart';
import 'game_screen.dart';
import 'player_profile_screen.dart';
import 'waiting_screen.dart';

class OnlineScreen extends StatefulWidget {
  final String game;
  const OnlineScreen({required this.game});
  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  final code = TextEditingController();
  final who = TextEditingController();
  bool busy = false;
  late final Future<int> count = RoomService.onlineCount();

  Future<void> _guard(Future<void> Function() f) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) toast(context, e is String ? e : 'Xatolik: ${AuthService.errorText(e)}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _lookup() => _guard(() async {
        if (who.text.trim().isEmpty) throw 'ID yoki username kiriting';
        final u = await FriendsService.find(who.text);
        if (u == null) throw 'O\u2018yinchi topilmadi';
        if (!mounted) return;
        FocusScope.of(context).unfocus();
        openPlayer(context, u['uid'] as String?);
      });

  Future<void> _quick() => _guard(() async {
        final (c, joined) = await RoomService.quick(widget.game);
        if (!mounted) return;
        if (joined) {
          Navigator.push(context, MaterialPageRoute(
              builder: (_) => GameScreen(game: widget.game, mode: 'online', room: c)));
        } else {
          Navigator.push(context, MaterialPageRoute(
              builder: (_) => WaitingScreen(code: c, game: widget.game, quick: true)));
        }
      });

  Future<void> _create() => _guard(() async {
        final c = await RoomService.create(widget.game);
        if (!mounted) return;
        Navigator.push(context, MaterialPageRoute(
            builder: (_) => WaitingScreen(code: c, game: widget.game)));
      });

  Future<void> _join() => _guard(() async {
        if (code.text.trim().length < 4) throw 'Xona kodini kiriting';
        final g = await RoomService.join(code.text);
        if (!mounted) return;
        Navigator.push(context, MaterialPageRoute(
            builder: (_) => GameScreen(game: g, mode: 'online', room: code.text.trim().toUpperCase())));
      });

  Widget _chip(IconData ic, Color col, String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ic, size: 15, color: col),
          const SizedBox(width: 6),
          Text(t, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _hero() => GestureDetector(
        onTap: busy ? null : _quick,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: C.ink,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: C.bg, shape: BoxShape.circle),
              child: Icon(Icons.bolt_rounded, color: C.gold, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Tezkor o\u2018yin',
                    style: TextStyle(color: C.bg, fontSize: 22, fontWeight: FontWeight.w800)),
                SizedBox(height: 3),
                Text('Reytingli \u00B7 raqib avtomatik topiladi',
                    style: TextStyle(color: C.onInk.withOpacity(.6), fontSize: 13, fontWeight: FontWeight.w500)),
              ]),
            ),
            Icon(Icons.arrow_forward_rounded, color: C.bg, size: 26),
          ]),
        ),
      );

  Widget _lookupCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('O\u2018yinchini qidirish', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text('ID yoki username bo\u2018yicha profil va statistikani ko\u2018ring',
              style: TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: C.bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.line),
                ),
                child: Row(children: [
                  Icon(Icons.search_rounded, color: C.muted, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: who,
                      autocorrect: false,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: tr('13381 yoki @id13381'),
                        hintStyle: TextStyle(color: C.muted, fontWeight: FontWeight.w400),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onSubmitted: (_) => _lookup(),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: busy ? null : _lookup,
              child: Container(
                height: 52,
                width: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(16)),
                child: Icon(Icons.arrow_forward_rounded, color: C.bg),
              ),
            ),
          ]),
        ]),
      );

  Widget _friendCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Do\u2018st bilan o\u2018ynash',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text('Xona oching va kodni do\u2018stingizga yuboring',
              style: TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: busy ? null : _create,
            child: Container(
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: C.muted.withOpacity(.5)),
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_rounded, size: 22),
                SizedBox(width: 6),
                Text('Xona yaratish', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Divider(color: C.line)),
            Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text('yoki kod bilan qo\u2018shiling', style: TextStyle(color: C.muted, fontSize: 12))),
            Expanded(child: Divider(color: C.line)),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: C.bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.line),
                ),
                child: Row(children: [
                  Icon(Icons.tag_rounded, color: C.muted, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: code,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 6,
                      style: const TextStyle(letterSpacing: 4, fontWeight: FontWeight.w800, fontSize: 17),
                      decoration: InputDecoration(
                        hintText: tr('Xona kodi'),
                        hintStyle: TextStyle(letterSpacing: 0, fontWeight: FontWeight.w400, color: C.muted, fontSize: 15),
                        counterText: '',
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onSubmitted: (_) => _join(),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: busy ? null : _join,
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(16)),
                child: Text('Kirish',
                    style: TextStyle(color: C.bg, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final guest = AuthService.user?.isAnonymous ?? false;
    final info = gameInfo(widget.game);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: TopBar('Online o\u2018yin')),
          SizedBox(
            height: 3,
            child: busy ? LinearProgressIndicator(color: C.ink, backgroundColor: Colors.transparent) : null,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  _chip(info.icon, C.ink, info.name),
                  const Spacer(),
                  FutureBuilder<int>(
                    future: count,
                    builder: (c, s) => _chip(Icons.circle, C.green, 'Online: ${s.data ?? 0}'),
                  ),
                ]),
                const SizedBox(height: 16),
                _hero(),
                const SizedBox(height: 14),
                _friendCard(),
                const SizedBox(height: 14),
                _lookupCard(),
                if (guest) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: C.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: C.line),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Mehmon sifatida kirgansiz',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text('Reyting va tangalar saqlanib qolishi uchun hisobingizga kiring',
                          style: TextStyle(color: C.muted, fontSize: 13)),
                      const SizedBox(height: 12),
                      WhiteButton('Google bilan kirish', () => _guard(AuthService.google),
                          icon: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(color: C.ink, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: const Text('G',
                                style: TextStyle(
                                    color: Color(0xFF4285F4), fontWeight: FontWeight.w900, fontSize: 17)),
                          )),
                    ]),
                  ),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
