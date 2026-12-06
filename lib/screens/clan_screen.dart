import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w show Text;
import '../data/countries.dart';
import '../i18n.dart';
import '../services/auth_service.dart';
import '../services/clan_service.dart';
import '../services/rank_service.dart';
import '../services/shop_service.dart';
import '../services/user_service.dart';
import '../theme.dart';
import '../widgets/clan_widgets.dart';
import '../widgets/common.dart';
import '../widgets/rank_widgets.dart';
import 'player_profile_screen.dart';

/// Clani bo'lsa — clan sahifasi, bo'lmasa — clanlar ro'yxati
void openClans(BuildContext context) {
  final id = ClanService.mine.value;
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => id != null ? ClanScreen(clanId: id) : const ClansScreen()),
  );
}

void openClan(BuildContext context, String id) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => ClanScreen(clanId: id)));
}

int? _emblem(Map<String, dynamic> d) => (d['emblem'] as num?)?.toInt();

// ====================================================================== ro'yxat
class ClansScreen extends StatefulWidget {
  const ClansScreen({super.key});
  @override
  State<ClansScreen> createState() => _ClansScreenState();
}

class _ClansScreenState extends State<ClansScreen> {
  final q = TextEditingController();
  List<Map<String, dynamic>>? results;
  bool busy = false;
  String? note;

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    final text = q.text.trim();
    if (text.isEmpty) {
      setState(() {
        results = null;
        note = null;
      });
      return;
    }
    setState(() {
      busy = true;
      note = null;
    });
    try {
      final r = await ClanService.search(text);
      if (!mounted) return;
      setState(() {
        results = r;
        note = r.isEmpty ? 'Clan topilmadi' : null;
      });
    } catch (e) {
      if (mounted) setState(() => note = AuthService.errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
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
              onChanged: (v) {
                if (v.trim().isEmpty && results != null) {
                  setState(() {
                    results = null;
                    note = null;
                  });
                }
              },
              decoration: InputDecoration(
                hintText: tr('Clan qidirish'),
                hintStyle: TextStyle(color: C.muted),
                border: InputBorder.none,
              ),
            ),
          ),
          busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: C.ink))
              : IconButton(onPressed: _search, icon: const Icon(Icons.arrow_forward_rounded)),
        ]),
      );

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      );

  Widget _row(Map<String, dynamic> d) {
    final cnt = (d['count'] as num?)?.toInt() ?? 0;
    final full = cnt >= ClanService.maxMembers;
    final about = '${d['about'] ?? ''}'.trim();
    final id = d['id'] as String;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => openClan(context, id),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          ClanPhoto(emblem: _emblem(d), size: 48, flag: d['flag'] as String?),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              w.Text('${d['name'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (about.isNotEmpty)
                w.Text(about,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: full ? C.red.withOpacity(.15) : C.card2,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('$cnt/${ClanService.maxMembers}',
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 13, color: full ? C.red : C.ink)),
          ),
        ]),
      ),
    );
  }

  Widget _list() {
    final r = results;
    if (r != null) {
      if (r.isEmpty) {
        return Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Center(child: Text(note ?? 'Clan topilmadi', style: TextStyle(color: C.muted))),
        );
      }
      return Column(children: [for (final d in r) _row(d)]);
    }
    if (note != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Center(child: Text(note!, style: TextStyle(color: C.muted))),
      );
    }
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ClanService.top(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(
                child: Text(AuthService.errorText(snap.error!), style: TextStyle(color: C.muted))),
          );
        }
        if (!snap.hasData) {
          return Padding(
            padding: const EdgeInsets.only(top: 32),
            child: Center(child: CircularProgressIndicator(color: C.ink)),
          );
        }
        final list = snap.data!;
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text('Hozircha clanlar yo‘q', style: TextStyle(color: C.muted)),
            ),
          );
        }
        return Column(children: [for (final d in list) _row(d)]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          const TopBar('Clanlar', titleIcon: Icon(Icons.shield_rounded, size: 22)),
          const SizedBox(height: 4),
          ValueListenableBuilder<String?>(
            valueListenable: ClanService.mine,
            builder: (_, id, __) {
              if (id != null) {
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _header('Mening clanim'),
                  ClanEntryCard(clanId: id),
                  const SizedBox(height: 4),
                ]);
              }
              return Column(children: [
                WhiteButton('Clan yaratish',
                    () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => const ClanEditScreen())),
                    icon: const Icon(Icons.add_rounded)),
                const SizedBox(height: 4),
                Text('Bitta clanga eng ko‘pi bilan 40 ta o‘yinchi kira oladi',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: C.muted, fontSize: 12)),
                const SizedBox(height: 12),
              ]);
            },
          ),
          _searchBox(),
          _header(results != null ? 'Qidiruv natijalari' : 'Top clanlar'),
          _list(),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}

// ======================================================================== clan sahifasi
class ClanScreen extends StatefulWidget {
  final String clanId;
  const ClanScreen({required this.clanId, super.key});
  @override
  State<ClanScreen> createState() => _ClanScreenState();
}

class _ClanScreenState extends State<ClanScreen> {
  bool busy = false;
  String get id => widget.clanId;
  String? get uid => AuthService.user?.uid;

  Future<bool> _confirm(String title, String text, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Bekor')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _run(Future<String?> Function() f, {String? ok, bool pop = false}) async {
    if (busy) return;
    setState(() => busy = true);
    final e = await f();
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) {
      toast(context, e);
      return;
    }
    if (ok != null) toast(context, ok);
    if (pop) Navigator.pop(context);
  }

  Future<void> _editTag(String current) async {
    final c = TextEditingController(text: current);
    String? err;
    final res = await showDialog<String>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (dc, setS) => AlertDialog(
          title: const Text('Mening TAG im'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: c,
              autofocus: true,
              maxLength: ClanService.tagMax,
              decoration: InputDecoration(
                hintText: tr('TAG (1–12 belgi)'),
                errorText: err,
              ),
              onChanged: (_) => setS(() => err = null),
            ),
            Text('Ismingiz yonida clan nomi o‘rniga ko‘rinadi',
                style: TextStyle(color: C.muted, fontSize: 12)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc), child: const Text('Bekor')),
            if (current.isNotEmpty)
              TextButton(
                  onPressed: () => Navigator.pop(dc, ''),
                  child: Text('O‘chirish', style: TextStyle(color: C.red))),
            TextButton(
              onPressed: () {
                final e = ClanService.validTag(c.text);
                if (e != null || c.text.trim().isEmpty) {
                  setS(() => err = e ?? 'TAG kamida 1 ta belgi bo‘lsin');
                  return;
                }
                Navigator.pop(dc, c.text);
              },
              child: const Text('Saqlash'),
            ),
          ],
        ),
      ),
    );
    c.dispose();
    if (res == null || !mounted) return;
    _run(() => ClanService.setTag(res), ok: res.isEmpty ? 'TAG o‘chirildi' : 'TAG saqlandi');
  }

  Widget _myTag() {
    final u = uid;
    if (u == null) return const SizedBox.shrink();
    return StreamBuilder<Map<String, dynamic>?>(
      stream: UserService.watch(u),
      builder: (context, s) {
        final cur = '${s.data?['clanTag'] ?? ''}'.trim();
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            onTap: () => _editTag(cur),
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(children: [
              Icon(Icons.sell_rounded, color: C.gold, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: cur.isEmpty
                    ? Text('TAG qo‘yish (1–12 belgi)', style: TextStyle(color: C.muted, fontSize: 15))
                    : Row(children: [
                        const Text('Mening TAG im  ', style: TextStyle(fontSize: 14)),
                        Flexible(child: ClanChip(cur, null, maxNameWidth: 140, showFlag: false)),
                      ]),
              ),
              Icon(Icons.edit_rounded, color: C.muted, size: 16),
            ]),
          ),
        );
      },
    );
  }

  Widget _stat(IconData ic, Color col, String v, String l) => Expanded(
        child: Column(children: [
          Icon(ic, color: col, size: 26),
          const SizedBox(height: 4),
          Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(l, style: TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );

  Widget _member(Map<String, dynamic> m, {required String? owner, required bool iAmOwner}) {
    final mid = m['uid'] as String;
    final isOwnerRow = mid == owner;
    final nm = '${m['name'] ?? 'Player'}';
    final rt = ((m[UserService.totalKey()] ?? 1200) as num).toInt();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => openPlayer(context, mid),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          Avatar(nm, photo: m['photo'] as String?, size: 42, frame: m['frame']),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: w.Text(nm,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: ShopService.of('name', m['nameColor'])?.c1 ?? C.ink)),
                ),
                if ('${m['clanTag'] ?? ''}'.trim().isNotEmpty) ...[
                  const SizedBox(width: 6),
                  ClanChip('${m['clanTag']}'.trim(), null, maxNameWidth: 80, showFlag: false),
                ],
                if (isOwnerRow) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: C.gold.withOpacity(.15),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.workspace_premium_rounded, size: 12, color: C.gold),
                      const SizedBox(width: 3),
                      Text('Rahbar',
                          style: TextStyle(
                              color: C.gold, fontSize: 10.5, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ],
              ]),
              Row(children: [
                Icon(Icons.emoji_events_rounded, size: 13, color: C.gold),
                const SizedBox(width: 3),
                Text('$rt', style: TextStyle(color: C.gold, fontSize: 12)),
                const SizedBox(width: 8),
                Flexible(
                  child: w.Text('@${m['username'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: C.muted, fontSize: 12)),
                ),
              ]),
            ]),
          ),
          RankBadge(RankService.of(RankService.starsOf(m)), size: 32, animated: false),
          if (iAmOwner && !isOwnerRow)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: C.muted),
              onSelected: (v) async {
                if (v == 'transfer') {
                  if (await _confirm('Rahbar qilish', '$nm ga rahbarlik topshirilsinmi?', 'Ha')) {
                    _run(() => ClanService.transfer(id, mid), ok: 'Rahbarlik topshirildi');
                  }
                } else if (v == 'kick') {
                  if (await _confirm('Chiqarib yuborish', '$nm clandan chiqarilsinmi?', 'Chiqarish')) {
                    _run(() => ClanService.kick(id, mid), ok: 'A‘zo clandan chiqarildi');
                  }
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'transfer', child: Text('Rahbar qilish')),
                PopupMenuItem(
                    value: 'kick',
                    child: Text('Chiqarib yuborish', style: TextStyle(color: C.red))),
              ],
            ),
        ]),
      ),
    );
  }

  Widget _members(List<String> memberIds, String? owner, bool iAmOwner) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ClanService.membersOf(id),
      builder: (context, s) {
        if (s.hasError) {
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Center(
                child: Text(AuthService.errorText(s.error!), style: TextStyle(color: C.muted))),
          );
        }
        if (!s.hasData) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(child: CircularProgressIndicator(color: C.ink)),
          );
        }
        int rating(Map<String, dynamic> m) =>
            ((m[UserService.totalKey()] ?? 1200) as num).toInt();
        final shown = s.data!.where((m) => memberIds.contains(m['uid'])).toList()
          ..sort((a, b) {
            if (a['uid'] == owner) return -1;
            if (b['uid'] == owner) return 1;
            return rating(b).compareTo(rating(a));
          });
        final total = shown.fold<int>(0, (p, m) => p + rating(m));
        final wins = shown.fold<int>(0, (p, m) => p + ((m['wins'] ?? 0) as num).toInt());
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(children: [
              _stat(Icons.groups_rounded, C.green, '${memberIds.length}/${ClanService.maxMembers}',
                  'A‘zolar'),
              _stat(Icons.emoji_events_rounded, C.gold, '$total', 'Jami reyting'),
              _stat(Icons.workspace_premium_rounded, const Color(0xFFA78BFA), '$wins', 'G‘alaba'),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Text('A‘zolar', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          for (final m in shown) _member(m, owner: owner, iAmOwner: iAmOwner),
        ]);
      },
    );
  }

  Widget _actions(bool isMember, bool isOwner, bool full, int count) {
    return ValueListenableBuilder<String?>(
      valueListenable: ClanService.mine,
      builder: (_, myId, __) {
        if (isMember) {
          return Column(children: [
            _myTag(),
            Row(children: [
              Expanded(
                child: DarkButton(
                  'Qidirish',
                  () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const ClansScreen())),
                  icon: Icons.search_rounded,
                  height: 42,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DarkButton(
                  'Chiqish',
                  () async {
                    if (await _confirm('Clandan chiqish', 'Clandan chiqasizmi?', 'Chiqish')) {
                      _run(() => ClanService.leave(id), ok: 'Clandan chiqdingiz');
                    }
                  },
                  icon: Icons.logout_rounded,
                  height: 42,
                ),
              ),
            ]),
            if (isOwner)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  count > 1
                      ? 'Chiqsangiz, rahbarlik eng eski a‘zoga o‘tadi'
                      : 'Chiqsangiz, clan o‘chiriladi',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.muted, fontSize: 12),
                ),
              ),
          ]);
        }
        if (myId != null) {
          return Text('Siz boshqa clandasiz. Qo‘shilish uchun avval undan chiqing',
              textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 13));
        }
        if (full) {
          return Text('Clan to‘lgan (40/40)',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.red, fontSize: 14, fontWeight: FontWeight.w700));
        }
        return WhiteButton(
          'Qo‘shilish',
          () => _run(() => ClanService.join(id), ok: 'Clanga qo‘shildingiz!'),
          loading: busy,
          icon: const Icon(Icons.login_rounded),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<Map<String, dynamic>?>(
          stream: ClanService.watch(id),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
              return Center(child: CircularProgressIndicator(color: C.ink));
            }
            final d = snap.data;
            if (d == null) {
              return Column(children: [
                const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: TopBar('Clan')),
                Expanded(
                  child: Center(child: Text('Clan topilmadi', style: TextStyle(color: C.muted))),
                ),
              ]);
            }
            final name = '${d['name'] ?? ''}';
            final about = '${d['about'] ?? ''}'.trim();
            final flag = d['flag'] as String?;
            final owner = d['owner'] as String?;
            final members = List<String>.from((d['members'] as List?) ?? const []);
            final isMember = uid != null && members.contains(uid);
            final isOwner = uid != null && owner == uid;
            final full = members.length >= ClanService.maxMembers;
            return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              TopBar(
                'Clan',
                trailing: isOwner
                    ? PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert_rounded),
                        onSelected: (v) async {
                          if (v == 'edit') {
                            Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => ClanEditScreen(clan: d)));
                          } else if (v == 'disband') {
                            if (await _confirm('Clanni tarqatish',
                                'Clan tarqatilsinmi? Barcha a‘zolar clandan chiqariladi.', 'Tarqatish')) {
                              _run(() => ClanService.disband(id), pop: true);
                            }
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('Tahrirlash')),
                          PopupMenuItem(
                              value: 'disband',
                              child: Text('Clanni tarqatish', style: TextStyle(color: C.red))),
                        ],
                      )
                    : null,
              ),
              const SizedBox(height: 2),
              Center(child: ClanPhoto(emblem: _emblem(d), size: 84, flag: flag)),
              const SizedBox(height: 8),
              Center(
                child: w.Text(name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 4),
              Center(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  w.Text(flagOf(flag), style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Text(countryName(flag), style: TextStyle(color: C.muted, fontSize: 14)),
                ]),
              ),
              const SizedBox(height: 10),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Clan haqida',
                      style: TextStyle(
                          color: C.muted, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  about.isEmpty
                      ? Text('Ma‘lumot kiritilmagan', style: TextStyle(color: C.muted))
                      : w.Text(about, style: const TextStyle(fontSize: 14.5, height: 1.35)),
                ]),
              ),
              const SizedBox(height: 10),
              _actions(isMember, isOwner, full, members.length),
              const SizedBox(height: 10),
              _members(members, owner, isOwner),
            ]);
          },
        ),
      ),
    );
  }
}

// =================================================================== yaratish / tahrirlash
class ClanEditScreen extends StatefulWidget {
  final Map<String, dynamic>? clan; // null — yangi clan
  const ClanEditScreen({this.clan, super.key});
  @override
  State<ClanEditScreen> createState() => _ClanEditScreenState();
}

class _ClanEditScreenState extends State<ClanEditScreen> {
  late final TextEditingController nameC =
      TextEditingController(text: '${widget.clan?['name'] ?? ''}');
  late final TextEditingController aboutC =
      TextEditingController(text: '${widget.clan?['about'] ?? ''}');
  late String flag = (widget.clan?['flag'] as String?) ?? '';
  late int emblem = ClanEmblems.clamp((widget.clan?['emblem'] as num?)?.toInt());
  bool saving = false;

  bool get isEdit => widget.clan != null;
  String get clanId => widget.clan!['id'] as String;

  @override
  void dispose() {
    nameC.dispose();
    aboutC.dispose();
    super.dispose();
  }

  Future<void> _pickFlag() async {
    final c = await pickCountry(context, selected: flag);
    if (c != null && mounted) setState(() => flag = c);
  }

  Future<void> _save() async {
    if (saving) return;
    FocusScope.of(context).unfocus();
    setState(() => saving = true);
    String? err;
    if (isEdit) {
      err = await ClanService.edit(clanId,
          name: nameC.text, about: aboutC.text, flag: flag, emblem: emblem);
      if (!mounted) return;
      if (err == null) {
        toast(context, 'Saqlandi');
        Navigator.pop(context);
        return;
      }
    } else {
      final r = await ClanService.create(
          name: nameC.text, about: aboutC.text, flag: flag, emblem: emblem);
      if (!mounted) return;
      if (r.error == null && r.id != null) {
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => ClanScreen(clanId: r.id!)));
        return;
      }
      err = r.error;
    }
    setState(() => saving = false);
    if (err != null) toast(context, err);
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(t, style: TextStyle(color: C.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final name = nameC.text.trim();
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: TopBar(isEdit ? 'Clanni tahrirlash' : 'Clan yaratish'),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              Center(child: ClanPhoto(emblem: emblem, size: 104)),
              _label('Clan emblemasi'),
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (var i = 0; i < ClanEmblems.count; i++)
                      GestureDetector(
                        onTap: () => setState(() => emblem = i),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: i == emblem ? C.gold : Colors.transparent, width: 2.5),
                          ),
                          child: ClanPhoto(emblem: i, size: 52),
                        ),
                      ),
                  ],
                ),
              ),
              _label('Clan nomi'),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: TextField(
                  controller: nameC,
                  maxLength: 20,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: tr('Clan nomi'),
                    hintStyle: TextStyle(color: C.muted),
                    border: InputBorder.none,
                  ),
                ),
              ),
              _label('Davlat bayrog‘i'),
              AppCard(
                onTap: _pickFlag,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  flag.isEmpty
                      ? Icon(Icons.flag_outlined, color: C.muted, size: 28)
                      : FlagCircle(flag, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(flag.isEmpty ? 'Davlat bayrog‘ini tanlang' : countryName(flag),
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: flag.isEmpty ? FontWeight.w400 : FontWeight.w700,
                            color: flag.isEmpty ? C.muted : C.ink)),
                  ),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
              _label('Clan haqida ma‘lumot'),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: TextField(
                  controller: aboutC,
                  maxLength: 200,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: tr('Clan haqida ma‘lumot'),
                    hintStyle: TextStyle(color: C.muted),
                    border: InputBorder.none,
                  ),
                ),
              ),
              _label('Ko‘rinishi'),
              Center(
                child: ClanChip(name.isEmpty ? tr('Clan nomi') : name, flag.isEmpty ? null : flag,
                    maxNameWidth: 200),
              ),
              const SizedBox(height: 22),
              WhiteButton(isEdit ? 'Saqlash' : 'Yaratish', _save, loading: saving),
              if (!isEdit) ...[
                const SizedBox(height: 10),
                Text('Bitta clanga eng ko‘pi bilan 40 ta o‘yinchi kira oladi',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: C.muted, fontSize: 12)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

// ============================================================================ davlat tanlash
Future<String?> pickCountry(BuildContext context,
    {String? selected, String? title, bool required = false}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    isDismissible: !required,
    enableDrag: !required,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => _CountrySheet(selected: selected, title: title),
  );
}

final _apos = RegExp('[\u2019\u02BB\u02BC`\u00B4\']');
String _norm(String s) => s.toLowerCase().replaceAll(_apos, '\u2018');

class _CountrySheet extends StatefulWidget {
  final String? selected;
  final String? title;
  const _CountrySheet({this.selected, this.title});
  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final list = kCountries
        .where((c) => q.isEmpty || _norm(c.name).contains(q) || c.code.toLowerCase() == q)
        .toList();
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SizedBox(
        height: mq.size.height * .8,
        child: Column(children: [
          const SizedBox(height: 16),
          Text(widget.title ?? 'Davlat bayrog‘ini tanlang',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              color: C.card2,
              child: Row(children: [
                Icon(Icons.search_rounded, color: C.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => q = _norm(v.trim())),
                    decoration: InputDecoration(
                      hintText: tr('Davlatni qidirish'),
                      hintStyle: TextStyle(color: C.muted),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ]),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (c, i) {
                final it = list[i];
                return ListTile(
                  leading: w.Text(it.flag, style: const TextStyle(fontSize: 26)),
                  title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  trailing: it.code == widget.selected
                      ? Icon(Icons.check_circle_rounded, color: C.gold)
                      : null,
                  onTap: () => Navigator.pop(c, it.code),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
