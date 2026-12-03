import 'package:flutter/material.dart' hide Text;
import '../i18n.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../services/user_service.dart';
import '../services/shop_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/clan_widgets.dart';
import 'player_profile_screen.dart';
import 'challenge_flow.dart';
import 'friend_chat_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final q = TextEditingController();
  Map<String, dynamic>? found;
  String? note;
  bool busy = false;

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      found = null;
      note = null;
    });
    try {
      final r = await FriendsService.find(q.text);
      if (!mounted) return;
      setState(() {
        found = r;
        note = r == null ? 'Foydalanuvchi topilmadi' : null;
      });
    } catch (e) {
      if (mounted) setState(() => note = 'Xatolik: ${AuthService.errorText(e)}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _add(Map<String, dynamic> t) async {
    try {
      final m = await FriendsService.sendRequest(t);
      if (!mounted) return;
      toast(context, m);
      setState(() => found = null);
    } catch (e) {
      if (mounted) toast(context, e is String ? e : AuthService.errorText(e));
    }
  }

  Future<void> _confirmRemove(String fid, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Do\u2018stlikdan o\u2018chirish'),
        content: Text('$name do\u2018stlar ro\u2018yxatidan o\u2018chirilsinmi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Yo\u2018q')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('O\u2018chirish')),
        ],
      ),
    );
    if (ok == true) {
      try {
        await FriendsService.remove(fid);
      } catch (_) {
        if (mounted) toast(context, 'Xatolik yuz berdi');
      }
    }
  }

  Widget _header(String t, {int? count}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [
          Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          if (count != null && count > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(10)),
              child: Text('$count',
                  style: TextStyle(color: C.onInk, fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ],
        ]),
      );

  Widget _meCard() {
    final u = AuthService.user;
    if (u == null) return const SizedBox();
    return StreamBuilder<Map<String, dynamic>?>(
      stream: UserService.watch(u.uid),
      builder: (c, s) {
        final d = s.data ?? {};
        final un = (d['username'] ?? '') as String;
        return AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onTap: un.isEmpty
              ? null
              : () {
                  Clipboard.setData(ClipboardData(text: '@$un'));
                  toast(context, 'Username nusxalandi');
                },
          child: Row(children: [
            Icon(Icons.alternate_email_rounded, color: C.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sizning username', style: TextStyle(color: C.muted, fontSize: 12)),
                Text(un.isEmpty ? '...' : '@$un',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ]),
            ),
            Text('ID: #${d['pid'] ?? ''}', style: TextStyle(color: C.muted, fontSize: 12)),
            const SizedBox(width: 8),
            Icon(Icons.copy_rounded, size: 18, color: C.muted),
          ]),
        );
      },
    );
  }

  Widget _searchBox() => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Row(children: [
          Icon(Icons.search_rounded, color: C.muted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: q,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              autocorrect: false,
              decoration: InputDecoration(
                hintText: tr('Username yoki ID bo\u2018yicha qidirish'),
                hintStyle: TextStyle(color: C.muted),
                border: InputBorder.none,
              ),
            ),
          ),
          busy
              ? SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: C.ink))
              : IconButton(onPressed: _search, icon: const Icon(Icons.arrow_forward_rounded)),
        ]),
      );

  Widget _foundCard() {
    final f = found;
    if (f == null) {
      if (note == null) return const SizedBox();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Center(child: Text(note!, style: TextStyle(color: C.muted))),
      );
    }
    final name = (f['name'] ?? 'Player') as String;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        onTap: () => openPlayer(context, f['uid'] as String?),
        child: Row(children: [
          Avatar(name, photo: f['photo'] as String?, size: 48, frame: f['frame']),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('@${f['username'] ?? ''} \u00B7 ID #${f['pid'] ?? ''}',
                  style: TextStyle(color: C.muted, fontSize: 13)),
            ]),
          ),
          _pill('Qo\u2018shish', Icons.person_add_alt_1_rounded, () => _add(f)),
        ]),
      ),
    );
  }

  Widget _pill(String t, IconData ic, VoidCallback tap, {bool filled = true}) => Material(
        color: filled ? C.ink : C.card2,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(ic, size: 17, color: filled ? C.onInk : C.ink),
              const SizedBox(width: 5),
              Text(t,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700, color: filled ? C.onInk : C.ink)),
            ]),
          ),
        ),
      );

  Widget _requests() => StreamBuilder<List<Map<String, dynamic>>>(
        stream: FriendsService.requests(),
        builder: (c, s) {
          final list = s.data ?? [];
          if (list.isEmpty) return const SizedBox();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _header('Do\u2018st so\u2018rovlari', count: list.length),
            for (final r in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    Avatar((r['name'] ?? 'Player') as String, photo: r['photo'] as String?, size: 44, frame: r['frame']),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${r['name'] ?? 'Player'}', maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('@${r['username'] ?? ''}', style: TextStyle(color: C.muted, fontSize: 12)),
                      ]),
                    ),
                    IconButton(
                      onPressed: () => FriendsService.decline(r['uid'] as String),
                      icon: Icon(Icons.close_rounded, color: C.red),
                    ),
                    IconButton.filled(
                      onPressed: () => FriendsService.accept(r['uid'] as String),
                      style: IconButton.styleFrom(backgroundColor: C.green, foregroundColor: C.onInk),
                      icon: const Icon(Icons.check_rounded),
                    ),
                  ]),
                ),
              ),
          ]);
        },
      );

  Widget _friendTile(String fid) => StreamBuilder<Map<String, dynamic>?>(
        stream: UserService.watch(fid),
        builder: (c, s) {
          final d = s.data ?? {};
          final name = (d['name'] ?? '...') as String;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => FriendChatScreen(
                          friendUid: fid, name: name, photo: d['photo'] as String?))),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: () => _confirmRemove(fid, name),
                child: Row(children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openPlayer(context, fid),
                    child: Avatar(name, photo: d['photo'] as String?, size: 46, frame: d['frame']),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        ),
                        if (d['clanId'] is String && (d['clanId'] as String).isNotEmpty) ...[
                          const SizedBox(width: 6),
                          ClanTag(d['clanId'], tag: d['clanTag'], maxNameWidth: 60),
                        ],
                      ]),
                      Row(children: [
                        Icon(Icons.emoji_events_rounded, size: 13, color: C.gold),
                        const SizedBox(width: 3),
                        Text('${d[UserService.totalKey()] ?? 1200}', style: TextStyle(color: C.gold, fontSize: 12)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text('@${d['username'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: C.muted, fontSize: 12)),
                        ),
                      ]),
                    ]),
                  ),
                  IconButton(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => FriendChatScreen(
                                friendUid: fid, name: name, photo: d['photo'] as String?))),
                    icon: const Icon(Icons.chat_bubble_outline_rounded),
                  ),
                  _pill('Chaqirish', Icons.sports_esports_rounded, () => startChallenge(context, fid)),
                ]),
              ),
            ),
          );
        },
      );

  Widget _friends() => StreamBuilder<List<String>>(
        stream: FriendsService.friendIds(),
        builder: (c, s) {
          final ids = s.data ?? [];
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _header('Do\u2018stlarim', count: ids.length),
            if (ids.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text('Hozircha do\u2018stlar yo\u2018q.\nYuqoridan username orqali qidirib qo\u2018shing.',
                      textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
                ),
              ),
            for (final id in ids) _friendTile(id),
            if (ids.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: 6),
                child: Center(
                  child: Text('O\u2018chirish uchun do\u2018stni uzoq bosing',
                      style: TextStyle(color: C.muted, fontSize: 11)),
                ),
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
        const TopBar('Do\u2018stlar', back: false, titleIcon: Icon(Icons.group_rounded, size: 22)),
        const SizedBox(height: 4),
        _meCard(),
        const SizedBox(height: 12),
        _searchBox(),
        _foundCard(),
        _requests(),
        _friends(),
        const SizedBox(height: 24),
      ]),
    );
  }
}
